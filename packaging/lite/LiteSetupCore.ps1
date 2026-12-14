#requires -Version 5.1

function Get-SafeLitePath([string]$Root, [string]$RelativePath) {
    $itemPath = [IO.Path]::GetFullPath((Join-Path $Root $RelativePath))
    if (!$itemPath.StartsWith([IO.Path]::GetFullPath($Root).TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "路径超出安装范围 $RelativePath"
    }
    for ($path = $itemPath; $path; $path = [IO.Path]::GetDirectoryName($path)) {
        if (Test-Path -LiteralPath $path -ErrorAction Stop) {
            $item = Get-Item -LiteralPath $path -Force
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "检测到目录链接或符号链接 $path"
            }
        }
    }
    return $itemPath
}

function Get-LiteFileHash([string]$Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Write-LiteConfig([string]$Path, [byte[]]$Content, [string]$Before, [string]$After) {
    if ((Get-LiteDigest $Content) -ne $After) { throw "待写入文件校验失败 $Path" }
    $temporary = Join-Path ([IO.Path]::GetDirectoryName($Path)) ([IO.Path]::GetRandomFileName())
    $stream = [IO.File]::Open($temporary, 'CreateNew', 'Write', 'None')
    try {
        try { $stream.Write($Content, 0, $Content.Length); $stream.Flush($true) }
        finally { $stream.Dispose() }
        if ((Get-LiteFileHash $temporary) -ne $After -or (Get-LiteFileHash $Path) -ne $Before) {
            throw "配置已变化或临时文件校验失败 $Path"
        }
        [IO.File]::Replace($temporary, $Path, [Management.Automation.Language.NullString]::Value)
    } finally {
        if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
    }
}

function Invoke-LiteConfigBatch([object[]]$Steps) {
    $completed = [Collections.Generic.Stack[object]]::new()
    try {
        foreach ($step in $Steps) {
            Write-LiteConfig $step.Path $step.AfterBytes $step.Before $step.After
            $completed.Push($step)
            if ((Get-LiteFileHash $step.Path) -ne $step.After) { throw "配置写入校验失败 $($step.Path)" }
        }
    } catch {
        $failure = $_
        while ($completed.Count) {
            $step = $completed.Pop()
            try { Write-LiteConfig $step.Path $step.BeforeBytes $step.After $step.Before }
            catch { Write-Warning "自动回退失败，请保留备份并尝试还原 $($step.Path)" }
        }
        throw $failure
    }
}

function Read-LiteSetupState([string]$Root, [string]$StateRoot, [string]$Path) {
    $state = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($state.Schema -ne 1 -or $state.Root -ne $Root -or $state.Run -notmatch '^[0-9a-f]{32}$' -or !$state.Files) {
        throw '安装记录与当前目录不匹配。请保留备份。'
    }
    $allowed = @(Get-LiteXmlPaths)
    $seen = @{}
    foreach ($file in $state.Files) {
        if ($file.RelativePath -notin $allowed -or $seen.ContainsKey([string]$file.RelativePath) -or
            $file.Original -notmatch '^[0-9A-Fa-f]{64}$' -or $file.Applied -notmatch '^[0-9A-Fa-f]{64}$' -or
            $file.Original -eq $file.Applied) { throw '安装记录中的文件名或哈希无效。' }
        $seen[[string]$file.RelativePath] = $true
        $backup = Get-SafeLitePath $StateRoot ('backups\' + $state.Run + '\' + $file.RelativePath)
        if ((Get-LiteFileHash $backup) -ne $file.Original) { throw "原始备份校验失败 $($file.RelativePath)" }
    }
    return $state
}

function Invoke-LiteSetupOperation([string]$Root, [string]$StateRoot, [ValidateSet('Install','Restore','Check')][string]$Mode) {
    $statePath = Get-SafeLitePath $StateRoot 'active.json'
    if (Test-Path -LiteralPath $statePath) {
        $state = Read-LiteSetupState $Root $StateRoot $statePath
        $steps = @(
            foreach ($file in $state.Files) {
                $dest = Get-SafeLitePath $Root $file.RelativePath
                $current = [IO.File]::ReadAllBytes($dest)
                $digest = Get-LiteDigest $current
                if ($digest -ne $file.Applied -and $digest -ne $file.Original) {
                    throw "文件已由管家更新或其他程序修改 $($file.RelativePath)。保留当前文件和备份。"
                }
                if ($digest -eq $file.Applied) {
                    $backup = Get-SafeLitePath $StateRoot ('backups\' + $state.Run + '\' + $file.RelativePath)
                    [pscustomobject]@{Path=$dest; Before=$digest; After=$file.Original
                        BeforeBytes=$current; AfterBytes=[IO.File]::ReadAllBytes($backup)}
                }
            }
        )
        if ($Mode -eq 'Check') {
            Write-Output "此安装包记录了 $($state.Files.Count) 份配置，目前有 $($steps.Count) 份处于 Lite 状态。"
        } elseif ($Mode -eq 'Install') {
            if ($steps.Count -ne $state.Files.Count) { throw '发现尚未完成的操作，请先执行还原后再安装。' }
            Write-Output '此安装包已经应用。原始备份已校验。'
        } else {
            $archive = Get-SafeLitePath $StateRoot ('restored-' + $state.Run + '.json')
            Invoke-LiteConfigBatch $steps
            [IO.File]::Move($statePath, $archive)
            Write-Output "已还原 $($steps.Count) 份配置。备份保留在 $StateRoot\backups。"
        }
        return
    }
    if ($Mode -eq 'Restore') { throw '未找到此安装包创建的还原记录。' }
    $changes = @(Get-LiteChanges -Root $Root)
    foreach ($change in $changes) { Write-Output "配置 $($change.RelativePath)" }
    if ($Mode -eq 'Check') {
        Write-Output "预计修改 $($changes.Count) 份配置。"
        return
    }
    if (!$changes.Count) { throw '当前配置没有可应用的更改，可能已使用其他方式精简。' }
    $run = [Guid]::NewGuid().ToString('N')
    $steps = @(
        foreach ($change in $changes) {
            $dest = Get-SafeLitePath $Root $change.RelativePath
            $original = [IO.File]::ReadAllBytes($dest)
            if ((Get-LiteDigest $original) -ne $change.OriginalHash) { throw "文件已发生变化 $($change.RelativePath)" }
            $backup = Get-SafeLitePath $StateRoot ('backups\' + $run + '\' + $change.RelativePath)
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($backup))
            [IO.File]::WriteAllBytes($backup, $original)
            if ((Get-LiteFileHash $backup) -ne $change.OriginalHash) { throw "备份写入校验失败 $backup" }
            [pscustomobject]@{Path=$dest; Before=$change.OriginalHash; After=$change.OutputHash
                BeforeBytes=$original; AfterBytes=$change.Bytes}
        }
    )
    $state = [ordered]@{
        Schema=1; Root=$Root; Run=$run
        Files=@($changes | ForEach-Object {
            [ordered]@{RelativePath=$_.RelativePath; Original=$_.OriginalHash; Applied=$_.OutputHash}
        })
    }
    $pending = Get-SafeLitePath $StateRoot ($run + '.json')
    [IO.File]::WriteAllText($pending, ($state | ConvertTo-Json -Depth 5), [Text.UTF8Encoding]::new($false))
    [IO.File]::Move($pending, $statePath)
    Invoke-LiteConfigBatch $steps
    Write-Output "已应用 $($changes.Count) 份配置。原始备份在 $StateRoot\backups。"
}

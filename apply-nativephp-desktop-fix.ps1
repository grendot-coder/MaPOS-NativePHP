$ErrorActionPreference = 'Stop'

$projectRoot = $PSScriptRoot
$composerLockPath = Join-Path $projectRoot 'composer.lock'
$electronEntryPath = Join-Path $projectRoot 'vendor\nativephp\desktop\resources\electron\electron-plugin\src\index.ts'
$windowApiPath = Join-Path $projectRoot 'vendor\nativephp\desktop\resources\electron\electron-plugin\src\server\api\window.ts'
$diagnosticsPath = Join-Path $projectRoot 'vendor\nativephp\desktop\resources\electron\electron-plugin\src\server\diagnostics.ts'

if (-not (Test-Path -LiteralPath $composerLockPath)) {
    throw "Composer lock file not found: $composerLockPath"
}

$composerLock = Get-Content -LiteralPath $composerLockPath -Raw | ConvertFrom-Json
$desktopPackage = $composerLock.packages | Where-Object { $_.name -eq 'nativephp/desktop' } | Select-Object -First 1
if (-not $desktopPackage -or $desktopPackage.version -ne '2.5.0') {
    $installedVersion = if ($desktopPackage) { $desktopPackage.version } else { 'not installed' }
    throw "This patch targets nativephp/desktop 2.5.0; found $installedVersion. Review it before changing the package version."
}

if (-not (Test-Path -LiteralPath $electronEntryPath)) {
    throw "NativePHP Electron entry point not found: $electronEntryPath"
}
if (-not (Test-Path -LiteralPath $windowApiPath)) {
    throw "NativePHP window API not found: $windowApiPath"
}

$source = [System.IO.File]::ReadAllText($electronEntryPath)
$windowSource = [System.IO.File]::ReadAllText($windowApiPath)
$newline = if ($source.Contains("`r`n")) { "`r`n" } else { "`n" }
$source = $source.Replace("`r`n", "`n")
$windowSource = $windowSource.Replace("`r`n", "`n")

$diagnosticsSource = @'
import { appendFile } from 'fs/promises';
import { app } from 'electron';
import { resolve } from 'path';

export function logDesktopDiagnostic(details: Record<string, unknown>): void {
    const path = resolve(app.getPath('userData'), 'desktop-diagnostics.log');
    const line = `${new Date().toISOString()} ${JSON.stringify(details)}\n`;

    void appendFile(path, line, 'utf8').catch((error: unknown) => {
        console.error('Unable to write desktop diagnostics:', error);
    });
}
'@
$diagnosticsSource = $diagnosticsSource.Replace("`r`n", "`n").TrimEnd("`n")
if (Test-Path -LiteralPath $diagnosticsPath) {
    $existingDiagnosticsSource = [System.IO.File]::ReadAllText($diagnosticsPath).Replace("`r`n", "`n").TrimEnd("`n")
    if ($existingDiagnosticsSource -ne $diagnosticsSource) {
        throw 'The NativePHP desktop diagnostics helper differs from the expected patch; review it before building.'
    }
} else {
    [System.IO.File]::WriteAllText($diagnosticsPath, $diagnosticsSource.Replace("`n", $newline) + $newline, [System.Text.UTF8Encoding]::new($false))
}

$oldDiagnosticImport = "import state from './server/state.js';"
$newDiagnosticImport = $oldDiagnosticImport + "`n" + "import { logDesktopDiagnostic } from './server/diagnostics.js';"
$oldHttpListener = @'
        session.defaultSession.webRequest.onBeforeSendHeaders(filter, (details, callback) => {
            details.requestHeaders['X-NativePHP-Secret'] = state.randomSecret;

            callback({ requestHeaders: details.requestHeaders });
        });
'@
$newHttpListener = @'
        session.defaultSession.webRequest.onBeforeSendHeaders(filter, (details, callback) => {
            details.requestHeaders['X-NativePHP-Secret'] = state.randomSecret;

            callback({ requestHeaders: details.requestHeaders });
        });

        session.defaultSession.webRequest.onCompleted(filter, (details) => {
            if (details.statusCode < 400) {
                return;
            }

            logDesktopDiagnostic({
                type: 'http-request-failed',
                method: details.method,
                resourceType: details.resourceType,
                statusCode: details.statusCode,
                url: details.url.replace(/[?#].*$/, ''),
            });
        });
'@
$oldWindowDiagnosticImport = "import state from '../state.js';"
$newWindowDiagnosticImport = $oldWindowDiagnosticImport + "`n" + "import { logDesktopDiagnostic } from '../diagnostics.js';"
$oldLoadFailureListener = @'
    window.webContents.on('did-fail-load', (event) => {
        console.error('failed to open window...', event);
    });
'@
$newLoadFailureListener = @'
    window.webContents.on('did-fail-load', (event, errorCode, errorDescription, validatedURL, isMainFrame) => {
        logDesktopDiagnostic({
            type: 'window-load-failed',
            windowId: id,
            errorCode,
            errorDescription,
            url: validatedURL.replace(/[?#].*$/, ''),
            isMainFrame,
        });
    });
'@
$oldHttpListener = $oldHttpListener.Replace("`r`n", "`n").TrimEnd("`n")
$newHttpListener = $newHttpListener.Replace("`r`n", "`n").TrimEnd("`n")
$oldLoadFailureListener = $oldLoadFailureListener.Replace("`r`n", "`n").TrimEnd("`n")
$newLoadFailureListener = $newLoadFailureListener.Replace("`r`n", "`n").TrimEnd("`n")

if (-not $source.Contains("import { logDesktopDiagnostic } from './server/diagnostics.js';")) {
    if (-not $source.Contains($oldDiagnosticImport)) {
        throw 'The NativePHP state import was not found; refusing to add diagnostics to an unknown source.'
    }
    $source = $source.Replace($oldDiagnosticImport, $newDiagnosticImport)
}
if (-not $source.Contains("type: 'http-request-failed'")) {
    if (-not $source.Contains($oldHttpListener)) {
        throw 'The NativePHP request-header listener was not found; refusing to add diagnostics to an unknown source.'
    }
    $source = $source.Replace($oldHttpListener, $newHttpListener)
}
if (-not $windowSource.Contains("import { logDesktopDiagnostic } from '../diagnostics.js';")) {
    if (-not $windowSource.Contains($oldWindowDiagnosticImport)) {
        throw 'The NativePHP window state import was not found; refusing to add diagnostics to an unknown source.'
    }
    $windowSource = $windowSource.Replace($oldWindowDiagnosticImport, $newWindowDiagnosticImport)
}
if (-not $windowSource.Contains("type: 'window-load-failed'")) {
    if (-not $windowSource.Contains($oldLoadFailureListener)) {
        throw 'The NativePHP window-load failure listener was not found; refusing to patch an unknown source.'
    }
    $windowSource = $windowSource.Replace($oldLoadFailureListener, $newLoadFailureListener)
}
if (-not $source.Contains("type: 'http-request-failed'") -or -not $windowSource.Contains("type: 'window-load-failed'")) {
    throw 'The NativePHP desktop diagnostic patch is incomplete.'
}

$source = $source.Replace("`n", $newline)
$windowSource = $windowSource.Replace("`n", $newline)
[System.IO.File]::WriteAllText($electronEntryPath, $source, [System.Text.UTF8Encoding]::new($false))
[System.IO.File]::WriteAllText($windowApiPath, $windowSource, [System.Text.UTF8Encoding]::new($false))

$oldHostFilter = '            urls: [`http://127.0.0.1:${state.phpPort}/*`],'
$newHostFilter = '            urls: [' + "`n" +
    '                `http://127.0.0.1:${state.phpPort}/*`,' + "`n" +
    '                `http://localhost:${state.phpPort}/*`,' + "`n" +
    '            ],'
$oldWindowAllClosed = @'
        app.on('window-all-closed', () => {
            if (process.platform !== 'darwin') {
                app.quit();
            }
        });
'@
$newWindowAllClosed = @'
        app.on('window-all-closed', () => {
            // MaPOS stays alive on Windows so a second launch can recreate the main window.
        });
'@
$oldWindowAllClosed = $oldWindowAllClosed.Replace("`r`n", "`n").TrimEnd("`n")
$newWindowAllClosed = $newWindowAllClosed.Replace("`r`n", "`n").TrimEnd("`n")

if ($source.Contains('// MaPOS single-instance recovery')) {
    if (-not $source.Contains('BrowserWindow.getAllWindows()') -or -not $source.Contains('screen.getPrimaryDisplay()')) {
        throw 'The NativePHP single-instance recovery patch is incomplete.'
    }

    if ($source.Contains($oldWindowAllClosed)) {
        $source = $source.Replace($oldWindowAllClosed, $newWindowAllClosed)
        $source = $source.Replace("`n", $newline)
        [System.IO.File]::WriteAllText($electronEntryPath, $source, [System.Text.UTF8Encoding]::new($false))
    } elseif (-not $source.Contains('MaPOS stays alive on Windows')) {
        throw 'The NativePHP window lifecycle patch is incomplete.'
    }

    if ($source.Contains($oldHostFilter)) {
        $source = $source.Replace($oldHostFilter, $newHostFilter)
        $source = $source.Replace("`n", $newline)
        [System.IO.File]::WriteAllText($electronEntryPath, $source, [System.Text.UTF8Encoding]::new($false))
    } elseif (-not $source.Contains('http://localhost:${state.phpPort}/*')) {
        throw 'The NativePHP loopback authentication filter is incomplete.'
    }

    Write-Output 'NativePHP recovery and desktop diagnostics are already applied.'
    exit 0
}

$oldImport = "import CrossProcessExports, { app, powerMonitor, session } from 'electron';"
$alreadyPatchedImport = "import CrossProcessExports, { app, BrowserWindow, powerMonitor, screen, session } from 'electron';"
$newImport = "import CrossProcessExports, { app, BrowserWindow, powerMonitor, screen, session } from 'electron';"
if ([string]::IsNullOrWhiteSpace($source)) {
    throw 'The NativePHP Electron entry point is empty.'
}
if (-not $source.Contains($oldImport) -and -not $source.Contains($alreadyPatchedImport)) {
    throw 'The expected NativePHP Electron import was not found; refusing to patch an unknown source version.'
}
if ($source.Contains($oldImport)) {
    if ($source.IndexOf($oldImport, $source.IndexOf($oldImport, [System.StringComparison]::Ordinal) + $oldImport.Length, [System.StringComparison]::Ordinal) -ge 0) {
        throw 'The NativePHP Electron import occurs more than once; refusing to patch an ambiguous source.'
    }
}

$oldHandler = @'
                    app.on('second-instance', (event, commandLine) => {
                        // Someone tried to run a second instance, we should focus our window.
                        if (this.mainWindow) {
                            if (this.mainWindow.isMinimized()) this.mainWindow.restore();
                            this.mainWindow.focus();
                        }

                        // the commandLine is array of strings in which last element is deep link url
                        notifyLaravel('events', {
                            event: '\\Native\\Desktop\\Events\\App\\OpenedFromURL',
                            payload: {
                                url: commandLine[commandLine.length - 1],
                            },
                        });
                    });
'@
$oldHandler = $oldHandler.Replace("`r`n", "`n").TrimEnd("`n")

$newHandler = @'
                    app.on('second-instance', (event, commandLine) => {
                        const mainWindow = BrowserWindow.getAllWindows()[0];

                        if (mainWindow && !mainWindow.isDestroyed()) {
                            if (mainWindow.isMinimized()) mainWindow.restore();

                            const bounds = mainWindow.getBounds();
                            const isVisibleOnDisplay = screen.getAllDisplays().some((display) => {
                                const area = display.workArea;

                                return bounds.x < area.x + area.width
                                    && bounds.x + bounds.width > area.x
                                    && bounds.y < area.y + area.height
                                    && bounds.y + bounds.height > area.y;
                            });

                            if (!isVisibleOnDisplay) {
                                const area = screen.getPrimaryDisplay().workArea;
                                mainWindow.setPosition(
                                    area.x + Math.max(0, (area.width - bounds.width) / 2),
                                    area.y + Math.max(0, (area.height - bounds.height) / 2),
                                );
                            }

                            mainWindow.show();
                            mainWindow.focus();
                        } else {
                            // MaPOS single-instance recovery: NativePHP boot recreates a closed window.
                            void notifyLaravel('booted');
                            setTimeout(() => {
                                if (BrowserWindow.getAllWindows().length === 0) {
                                    void notifyLaravel('booted');
                                }
                            }, 500);
                        }

                        // the commandLine is array of strings in which last element is deep link url
                        notifyLaravel('events', {
                            event: '\\Native\\Desktop\\Events\\App\\OpenedFromURL',
                            payload: {
                                url: commandLine[commandLine.length - 1],
                            },
                        });
                    });
'@
$newHandler = $newHandler.Replace("`r`n", "`n").TrimEnd("`n")

if ($source.IndexOf($oldHandler, [System.StringComparison]::Ordinal) -lt 0) {
    throw 'The expected NativePHP second-instance handler was not found; refusing to patch an unknown source version.'
}
if ($source.IndexOf($oldHandler, $source.IndexOf($oldHandler, [System.StringComparison]::Ordinal) + $oldHandler.Length, [System.StringComparison]::Ordinal) -ge 0) {
    throw 'The NativePHP second-instance handler occurs more than once; refusing to patch an ambiguous source.'
}
if ($source.IndexOf($oldHostFilter, [System.StringComparison]::Ordinal) -lt 0) {
    throw 'The expected NativePHP loopback authentication filter was not found; refusing to patch an unknown source.'
}
if ($source.IndexOf($oldHostFilter, $source.IndexOf($oldHostFilter, [System.StringComparison]::Ordinal) + $oldHostFilter.Length, [System.StringComparison]::Ordinal) -ge 0) {
    throw 'The NativePHP loopback authentication filter occurs more than once; refusing to patch an ambiguous source.'
}
if ($source.IndexOf($oldWindowAllClosed, [System.StringComparison]::Ordinal) -lt 0) {
    throw 'The expected NativePHP window-all-closed handler was not found; refusing to patch an unknown source.'
}

$source = $source.Replace($oldImport, $newImport).Replace($oldHandler, $newHandler).Replace($oldHostFilter, $newHostFilter).Replace($oldWindowAllClosed, $newWindowAllClosed)
$source = $source.Replace("`n", $newline)
[System.IO.File]::WriteAllText($electronEntryPath, $source, [System.Text.UTF8Encoding]::new($false))

Write-Output 'Applied NativePHP recovery and desktop diagnostics for nativephp/desktop 2.5.0.'

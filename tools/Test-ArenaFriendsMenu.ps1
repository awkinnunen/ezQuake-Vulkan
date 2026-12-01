# ARENA-FRIENDS-001, OpenAI Codex, 2026-09-25. Native menus in an isolated profile.
param([string]$Label='arena-friends-menu',[ValidateSet('Release','Debug')][string]$Configuration='Release')
$ErrorActionPreference='Stop';$root=Split-Path $PSScriptRoot -Parent
function Frames([int]$n=20){1..$n|ForEach-Object{if($_%8 -eq 0){'dev_local_menu checkpoint'};'wait'}}
$steps=@('developer 1','con_notifytime 0','menu_ingame 1','disconnect','menu_main')+(Frames)+@('screenshot',
 'dev_local_menu mainkey HOME','dev_local_menu mainkey DOWNARROW','dev_local_menu mainkey DOWNARROW','dev_local_menu mainkey ENTER',
 'echo ARENA_FRIENDS_ROWS','dev_local_menu rows')+(Frames)+@('screenshot',
 'dev_local_menu mouse 200 108','echo ARENA_FRIENDS_MAP','dev_local_menu inspect')+(Frames)+@('screenshot',
 'dev_local_menu key ESCAPE','menu_friends','echo ARENA_FRIENDS_ALIAS','dev_local_menu inspect','dev_friends status')+(Frames)+@('screenshot',
 'dev_local_menu select "Copy invitation"','dev_local_menu key ENTER','dev_local_menu select "Paste invitation and join"')+(Frames)+@('screenshot',
 'dev_friends stage qw/menu-invitation.txt')+(Frames)+@('echo ARENA_FRIENDS_CONFIRM','dev_friends status','screenshot',
 'dev_friends key ESCAPE','echo ARENA_FRIENDS_CANCEL','dev_friends status','dev_local_menu inspect',
 'dev_friends stage qw/menu-invitation.txt')+(Frames)+@('dev_friends key DOWNARROW','dev_friends key ENTER','echo ARENA_FRIENDS_CANCEL_BUTTON','dev_friends status',
 'menu_local','dev_local_menu select "Who can join"','dev_local_menu key ENTER','echo ARENA_FRIENDS_ACCESS','dev_local_menu inspect',
 'dev_local_menu friends 0','dev_local_menu map dm6','dev_local_menu bots 0','dev_local_menu select "Start new local game"','dev_local_menu key ENTER')+(Frames 180)+@(
 'togglemenu','menu_friends','echo ARENA_FRIENDS_INGAME','dev_local_menu inspect','dev_local_menu rows')+(Frames)+@('screenshot',
 'dev_local_menu key ESCAPE','echo ARENA_FRIENDS_BACK','dev_local_menu inspect','dev_friends status','screenshot')
& "$PSScriptRoot/Test-VulkanRuntime.ps1" -Label $Label -Configuration $Configuration -GameLibrary "$env:EZQUAKE_GAME_DIR/qw/qwprogs.dll" -Commands $steps -TimeoutSeconds 180 -PrepareProfile {
 param($p)
 '// Isolated fixture.' | Set-Content -Encoding ascii "$p/qw/server.cfg"
 # Public, synthetic parser fixture; never joined and never registered with the OS.
 $invite='ezquake-vulkan://join?v=1&service=fragnet&room=EZV-0123456789ABCDEF#key='+('A'*64)+'&fp='+('B'*64)
 [IO.File]::WriteAllText("$p/qw/menu-invitation.txt",$invite)
}
$profile="$root/cache/runtime-$Label";$log=Get-Content "$profile/qw/qconsole.log" -Raw
function Section([string]$name){return [regex]::Match($log,"(?s)$name\r?\n(.*?)(?=ARENA_FRIENDS_[A-Z_]+\r?\n|CODEX_SMOKE_COMPLETE)").Groups[1].Value}
$rows=Section 'ARENA_FRIENDS_ROWS'
foreach($label in @('Choose map','Start new local game','Open / resume invitations','Copy invitation','Paste invitation and join','Invitation links')){
 if($rows -notmatch ('ARENA_ROW[^\r\n]*label='+[regex]::Escape($label))){throw "Missing unified row: $label"}
}
if($rows -match 'label=Friends / invitations'){throw 'Redundant submenu remains'}
if($rows -notmatch 'enabled=0 label=Copy invitation' -or $rows -notmatch 'enabled=1 label=Paste invitation and join'){throw 'Offline action policy mismatch'}
if((Section 'ARENA_FRIENDS_MAP') -notmatch 'choosing_map=1'){throw 'Map picker did not open'}
if((Section 'ARENA_FRIENDS_ALIAS') -notmatch 'ARENA_UI row=9 friends_row=9 choosing_map=0' -or (Section 'ARENA_FRIENDS_ALIAS') -notmatch 'FRIENDS_UI menu=1 confirm=0[^\r\n]*arena=1'){throw 'Legacy alias did not focus the unified page'}
if((Section 'ARENA_FRIENDS_CONFIRM') -notmatch 'FRIENDS_UI menu=1 confirm=2'){throw 'Invitation confirmation missing'}
foreach($name in @('ARENA_FRIENDS_CANCEL','ARENA_FRIENDS_CANCEL_BUTTON')){if((Section $name) -notmatch 'FRIENDS_UI menu=1 confirm=0[^\r\n]*arena=1'){throw "Cancel did not return to Local Arena: $name"}}
if((Section 'ARENA_FRIENDS_ACCESS') -notmatch 'access_friends=1'){throw 'Friends access setting failed'}
if((Section 'ARENA_FRIENDS_INGAME') -notmatch 'connected=1' -or (Section 'ARENA_FRIENDS_INGAME') -notmatch 'parent_ingame=1'){throw 'In-game shortcut context lost'}
if((Section 'ARENA_FRIENDS_BACK') -notmatch 'parent_ingame=1 access_friends=0 ingame=1'){throw 'Back did not return to the in-game menu'}
if($log.Contains('A'*64) -or $log.Contains('B'*64)){throw 'Synthetic invitation secret leaked to the log'}
@{author='OpenAI Codex';date='2026-09-25';pass=$true;scope='Unified rows, keyboard, map picker, policy, invitation confirmation/cancel, legacy shortcut, local start and in-game return';exeSHA256=(Get-FileHash "$root/build-msvc-x64/$Configuration/ezquake.exe").Hash}|ConvertTo-Json|Set-Content -Encoding utf8 "$profile/arena-friends-results.json"
'PASS: unified Local Arena/Friends menu and confirmation navigation.'

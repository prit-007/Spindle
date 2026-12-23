import 'dart:io';

/// Builds a Windows installer for Spindle using the Inno Setup compiler.
///
/// Pipeline (run on Windows):
///   flutter build windows --release
///   dart run tool/build_installer.dart
///
/// Flags:
///   --dry-run  Generate the .iss without requiring a Windows release build or
///              the Inno Setup compiler. Use this to validate the script on any
///              host.
///   --iscc     Absolute path to ISCC.exe when it is not resolvable from PATH.

const _publisher = "Prit V. Vasani";
const _homeUrl = 'https://github.com/prit-007/Spindle';
// Stable AppId so Windows Update / upgrades install over a previous version.
const _appId = '{{6c1a2b3d-4e5f-6789-abcd-ef0123456789}}';

const _exeName = 'spindle.exe';
const _iconPath = 'apps/player_app/windows/runner/resources/app_icon.ico';
const _licensePath = 'LICENSE';
const _outputDir = 'build/installers';
const _releaseDir = 'apps/player_app/build/windows/x64/runner/Release';

void main(List<String> args) {
  final dryRun = args.contains('--dry-run');
  final isccOverride = _flagValue(args, '--iscc');

  final version = _appVersion();
  final exe = File('$_releaseDir/$_exeName');
  if (!dryRun && !exe.existsSync()) {
    stderr.writeln('Error: $_releaseDir/$_exeName not found.');
    stderr.writeln('Run `flutter build windows --release` first.');
    exit(1);
  }

  final outputDir = Directory(_outputDir)..createSync(recursive: true);
  final issFile = File('${outputDir.path}/spindle_setup_$version.iss');
  issFile.writeAsStringSync(_buildIss(version, exe));
  stdout.writeln('Wrote ${issFile.path}');

  final iscc = isccOverride ?? _findIscc();
  if (iscc == null) {
    stdout.writeln(
      'iscc not found on PATH. Install Inno Setup from '
      'https://jrsoftware.org/isdl.php and re-run, or pass --iscc <path>.',
    );
    if (dryRun) return;
    exit(1);
  }

  stdout.writeln('Compiling installer with $iscc ...');
  final result = Process.runSync(iscc, [issFile.path]);
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != 0) exit(result.exitCode);
  stdout.writeln('Installer: ${outputDir.path}/spindle_setup_$version.exe');
}

String _appVersion() {
  final pubspecFile = File('apps/player_app/pubspec.yaml');
  final pubspec = pubspecFile.existsSync()
      ? pubspecFile.readAsStringSync()
      : File('pubspec.yaml').readAsStringSync();
  final match = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)',
    multiLine: true,
  ).firstMatch(pubspec);
  if (match == null) {
    stderr.writeln('Could not parse version from pubspec.yaml.');
    exit(1);
  }
  return match.group(1)!;
}

String _buildIss(String version, File exe) {
  final releaseDir = exe.parent.absolute.path;
  final icon = File(_iconPath);
  final iconLine = icon.existsSync()
      ? 'SetupIconFile=${icon.absolute.path}\n'
      : '';
  final license = File(_licensePath).absolute.path;
  final outputDir = Directory(_outputDir).absolute.path;

  return '''
[Setup]
AppId=$_appId
AppName=Spindle
AppVersion=$version
AppVerName=Spindle $version
VersionInfoVersion=$version
AppPublisher=$_publisher
AppPublisherURL=$_homeUrl
AppSupportURL=$_homeUrl
AppUpdatesURL=$_homeUrl
DefaultDirName={localappdata}\\Spindle
DefaultGroupName=Spindle
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
WizardStyle=modern
OutputDir=$outputDir
OutputBaseFilename=spindle_setup_$version
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
${iconLine}LicenseFile=$license
UninstallDisplayName=Spindle
UninstallDisplayIcon={app}\\$_exeName
CloseApplications=yes

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "$releaseDir\\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\\Spindle"; Filename: "{app}\\$_exeName"
Name: "{autodesktop}\\Spindle"; Filename: "{app}\\$_exeName"; Tasks: desktopicon

[Run]
Filename: "{app}\\$_exeName"; Description: "{cm:LaunchProgram,Spindle}"; Flags: nowait postinstall skipifsilent
''';
}

String? _findIscc() {
  final pathEnv = Platform.environment['PATH'] ?? '';
  final separator = Platform.isWindows ? ';' : ':';
  for (final dir in pathEnv.split(separator)) {
    if (dir.isEmpty) continue;
    final candidate = File('$dir${Platform.pathSeparator}iscc.exe');
    if (candidate.existsSync()) return candidate.path;
  }
  const candidates = <String>[
    r'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
    r'C:\Program Files\Inno Setup 6\ISCC.exe',
  ];
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  return null;
}

String? _flagValue(List<String> args, String flag) {
  final index = args.indexOf(flag);
  if (index == -1 || index + 1 >= args.length) return null;
  return args[index + 1];
}

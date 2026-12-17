"""Check the actual product before packaging it. XcodeGen can default to 1.0 (1)."""
import pathlib, plistlib, sys
app=pathlib.Path(sys.argv[1])
for bundle, suffix in [(app,''),(app/'PlugIns/PrintShare.appex','.Share')]:
    info=plistlib.loads((bundle/'Info.plist').read_bytes())
    assert info['CFBundleIdentifier']=='com.mbaniya.PrintConf'+suffix
    assert info['CFBundleShortVersionString']=='0.2.0'
    assert info['CFBundleVersion']=='5'
    assert (bundle/info['CFBundleExecutable']).is_file()
    print(info['CFBundleIdentifier'], info['CFBundleShortVersionString'], info['CFBundleVersion'])

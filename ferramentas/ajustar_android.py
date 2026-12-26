"""Prepara a pasta android/ criada pelo `flutter create`."""
import shutil
from pathlib import Path

p = Path("android/app/src/main/AndroidManifest.xml")
s = p.read_text()


def trocar(antes, depois):
    global s
    if s.count(antes) != 1:
        raise SystemExit(f"O modelo do Flutter mudou, não achei: {antes}")
    s = s.replace(antes, depois)


trocar(
    "    <application",
    """    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
    <application""",
)
trocar('android:label="videos"', 'android:label="Anno"')
trocar('android:name=".MainActivity"',
       'android:name="com.ryanheise.audioservice.AudioServiceActivity"')
trocar('android:name="${applicationName}"', 'android:name=".Anno"')
trocar(
    "    </application>",
    """        <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService"/>
            </intent-filter>
        </service>
        <receiver
            android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON"/>
            </intent-filter>
        </receiver>
    </application>""",
)
p.write_text(s)

shutil.copytree("ferramentas/icone/res", "android/app/src/main/res",
                dirs_exist_ok=True)

# Reaproveita tarefas já feitas, inclusive de outra máquina.
propriedades = Path("android/gradle.properties")
propriedades.write_text(
    propriedades.read_text().rstrip()
    + "\norg.gradle.caching=true\norg.gradle.parallel=true\n"
)

codigo = Path("android/app/src/main/kotlin/dev/jefferson/videos")
if not codigo.is_dir():
    raise SystemExit(f"O modelo do Flutter mudou, não achei: {codigo}")
shutil.copy("ferramentas/android/Anno.kt", codigo)
shutil.copy("ferramentas/android/proguard-rules.pro", "android/app")

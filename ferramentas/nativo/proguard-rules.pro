# Anno.kt procura estes nomes em tempo de execução.
-keepclassmembers class com.ryanheise.audioservice.AudioService {
    static com.ryanheise.audioservice.AudioService instance;
    android.os.PowerManager$WakeLock wakeLock;
    public boolean isPlaying();
}

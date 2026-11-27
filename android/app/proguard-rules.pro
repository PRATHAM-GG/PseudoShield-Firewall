# Keep native callback methods called from JNI (no @JvmStatic in bytecode)
-keep class com.pseudoshield.firewall.TunStack {
    public static void onTcpAccept(int, byte[], int, byte[], int);
    public static void onTcpData(int, byte[]);
    public static void onTcpClosed(int);
}

# Keep native methods in TunStack
-keep class com.pseudoshield.firewall.TunStack {
    native <methods>;
}

# Keep the companion object INSTANCE
-keep class com.pseudoshield.firewall.TunStack$Companion { *; }
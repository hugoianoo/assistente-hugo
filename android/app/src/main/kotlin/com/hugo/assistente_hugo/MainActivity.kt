package com.hugo.assistente_hugo

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode

// Fundo transparente: o Flutter desenha por cima do papel de parede.
class MainActivity : FlutterActivity() {
    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent
}

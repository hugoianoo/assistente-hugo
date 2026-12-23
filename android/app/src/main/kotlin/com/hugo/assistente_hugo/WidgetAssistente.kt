package com.hugo.assistente_hugo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget da tela inicial: abas Tarefas, Trabalhos e Notas.
 * O conteúdo já vem pronto do Flutter (lib/widget_android.dart) no campo "conteudo".
 */
class WidgetAssistente : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == TROCAR_ABA) {
            val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0)
            val aba = intent.data?.getQueryParameter("aba") ?: return
            HomeWidgetPlugin.getData(context).edit().putString("aba_$id", aba).commit()
            desenhar(context, AppWidgetManager.getInstance(context), id)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) desenhar(context, appWidgetManager, id)
        // De tempos em tempos busca na nuvem o que mudou nos outros aparelhos.
        val ultima = widgetData.getString("atualizado", null)?.toLongOrNull() ?: 0
        if (System.currentTimeMillis() - ultima > 25 * 60 * 1000) {
            HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("assistente://atualizar")).send()
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val e = HomeWidgetPlugin.getData(context).edit()
        for (id in appWidgetIds) e.remove("aba_$id")
        e.apply()
        super.onDeleted(context, appWidgetIds)
    }

    companion object {
        private const val TROCAR_ABA = "com.hugo.assistente_hugo.TROCAR_ABA"

        fun abaDe(context: Context, id: Int): String =
            HomeWidgetPlugin.getData(context).getString("aba_$id", null) ?: "tarefas"

        fun redesenharTodos(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            for (id in m.getAppWidgetIds(ComponentName(context, WidgetAssistente::class.java))) {
                desenhar(context, m, id)
            }
        }

        private fun desenhar(context: Context, m: AppWidgetManager, id: Int) {
            val aba = abaDe(context, id)
            val v = RemoteViews(context.packageName, R.layout.widget_assistente)

            for ((nome, vista) in listOf(
                "tarefas" to R.id.aba_tarefas,
                "trabalhos" to R.id.aba_trabalhos,
                "notas" to R.id.aba_notas,
            )) {
                val ativa = nome == aba
                v.setInt(vista, "setBackgroundResource", if (ativa) R.drawable.widget_aba else 0)
                v.setTextColor(vista, context.getColor(if (ativa) R.color.widget_texto else R.color.widget_apagado))
                val troca = Intent(context, WidgetAssistente::class.java)
                    .setAction(TROCAR_ABA)
                    .setData(Uri.parse("assistente://aba?aba=$nome"))
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                v.setOnClickPendingIntent(
                    vista,
                    PendingIntent.getBroadcast(
                        context, id, troca, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
            }

            val novo = Intent(context, AcaoWidget::class.java).setData(Uri.parse("assistente://novo?aba=$aba"))
            v.setOnClickPendingIntent(
                R.id.novo,
                PendingIntent.getActivity(
                    context, id, novo, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            val lista = Intent(context, ListaWidget::class.java).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            lista.data = Uri.parse(lista.toUri(Intent.URI_INTENT_SCHEME))
            @Suppress("DEPRECATION")
            v.setRemoteAdapter(R.id.lista, lista)
            v.setEmptyView(R.id.lista, R.id.vazio)
            val temConta = HomeWidgetPlugin.getData(context).getString("conteudo", null) != null
            v.setTextViewText(
                R.id.vazio,
                when {
                    !temConta -> "Abra o Assistente e entre na sua conta."
                    aba == "trabalhos" -> "Nenhum trabalho marcado."
                    aba == "notas" -> "Nenhuma nota."
                    else -> "Nenhuma tarefa."
                },
            )
            v.setViewVisibility(R.id.novo, if (temConta) View.VISIBLE else View.INVISIBLE)
            val abrir = Intent(context, AcaoWidget::class.java).setData(Uri.parse("assistente://abrir?aba=$aba"))
            v.setOnClickPendingIntent(
                R.id.vazio,
                PendingIntent.getActivity(
                    context, id, abrir, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            // Cada linha completa este modelo com o que foi tocado (por isso é MUTABLE).
            v.setPendingIntentTemplate(
                R.id.lista,
                PendingIntent.getActivity(
                    context, id, Intent(context, AcaoWidget::class.java).setAction("linha"),
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        if (android.os.Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0,
                ),
            )

            m.updateAppWidget(id, v)
            @Suppress("DEPRECATION")
            m.notifyAppWidgetViewDataChanged(id, R.id.lista)
        }
    }
}

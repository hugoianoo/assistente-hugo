package com.hugo.assistente_hugo

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject

/** Monta as linhas da aba aberta no widget. */
class ListaWidget : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        Linhas(applicationContext, intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0))
}

private class Linhas(val context: Context, val widget: Int) : RemoteViewsService.RemoteViewsFactory {
    private var aba = "tarefas"
    private var itens = listOf<JSONObject>()

    override fun onCreate() {}
    override fun onDestroy() {}

    override fun onDataSetChanged() {
        aba = WidgetAssistente.abaDe(context, widget)
        itens = try {
            val l = JSONObject(HomeWidgetPlugin.getData(context).getString("conteudo", null) ?: "{}").optJSONArray(aba)
            val todos = if (l == null) emptyList() else List(l.length()) { l.getJSONObject(it) }
            // Notas: só a da aba escolhida, com o texto inteiro.
            if (aba == "notas" && todos.isNotEmpty()) {
                listOf(todos[WidgetAssistente.notaAberta(context, widget, todos)])
            } else {
                todos
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    override fun getCount() = itens.size
    override fun getItemId(position: Int) = itens.getOrNull(position)?.optString("id").hashCode().toLong()
    override fun hasStableIds() = false
    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount() = 4

    override fun getViewAt(position: Int): RemoteViews {
        val item = itens.getOrNull(position) ?: return RemoteViews(context.packageName, R.layout.widget_trabalho)
        if (item.has("secao")) {
            return RemoteViews(context.packageName, R.layout.widget_secao)
                .apply { setTextViewText(R.id.titulo, item.optString("secao")) }
        }
        if (aba == "notas") return nota(item)
        val v = if (aba == "trabalhos") RemoteViews(context.packageName, R.layout.widget_trabalho) else tarefa(item)
        v.setTextViewText(R.id.titulo, item.optString("titulo"))
        val detalhe = item.optString("detalhe")
        v.setTextViewText(R.id.detalhe, detalhe)
        v.setViewVisibility(R.id.detalhe, if (detalhe.isEmpty()) View.GONE else View.VISIBLE)
        v.setOnClickFillInIntent(
            R.id.linha,
            when (aba) {
                "trabalhos" -> toque("trabalho", item)
                // No mercado, tocar em qualquer lugar da linha risca o item, como no app.
                "mercado" -> marcar(item)
                else -> toque("tarefa", item)
            },
        )
        return v
    }

    private fun nota(item: JSONObject): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_nota)
        val texto = item.optString("detalhe")
        v.setTextViewText(R.id.titulo, texto.ifEmpty { "Toque para escrever…" })
        v.setTextColor(R.id.titulo, context.getColor(if (texto.isEmpty()) R.color.widget_apagado else R.color.widget_texto))
        v.setOnClickFillInIntent(R.id.linha, toque("nota", item))
        return v
    }

    private fun marcar(item: JSONObject) = toque("feita", item, "&v=${!item.optBoolean("feita")}&lista=$aba")

    private fun tarefa(item: JSONObject): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_tarefa)
        val feita = item.optBoolean("feita")
        v.setImageViewResource(R.id.marcar, if (feita) R.drawable.widget_feita else R.drawable.widget_a_fazer)
        v.setContentDescription(R.id.marcar, if (feita) "Desmarcar" else "Marcar")
        v.setInt(
            R.id.titulo, "setPaintFlags",
            Paint.ANTI_ALIAS_FLAG or if (feita) Paint.STRIKE_THRU_TEXT_FLAG else 0,
        )
        v.setTextColor(R.id.titulo, context.getColor(if (feita) R.color.widget_apagado else R.color.widget_texto))
        // Espaço maior entre uma semana e outra, como no app.
        v.setViewVisibility(R.id.espaco, if (item.optBoolean("espaco")) View.VISIBLE else View.GONE)
        v.setOnClickFillInIntent(R.id.marcar, marcar(item))
        return v
    }

    private fun toque(acao: String, item: JSONObject, mais: String = "") =
        Intent().setData(Uri.parse("assistente://$acao?id=${Uri.encode(item.optString("id"))}$mais"))
}

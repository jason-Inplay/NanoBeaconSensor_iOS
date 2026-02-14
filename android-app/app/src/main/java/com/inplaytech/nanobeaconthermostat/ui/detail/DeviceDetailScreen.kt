package com.inplaytech.nanobeaconthermostat.ui.detail

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.TextButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogEntity
import com.inplaytech.nanobeaconthermostat.domain.model.TemperatureUnit
import com.inplaytech.nanobeaconthermostat.util.Formatters
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import kotlin.math.max
import kotlin.math.roundToInt

@Composable
fun DeviceDetailScreen(viewModel: DeviceDetailViewModel, onOpenSensorSettings: (String) -> Unit) {
    val state by viewModel.uiState.collectAsState()
    val clipboard = LocalClipboardManager.current
    var advExpanded by rememberSaveable(state.deviceKey) { mutableStateOf(false) }

    Scaffold { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .padding(16.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                if (state.customName.isBlank()) state.localName else state.customName,
                style = MaterialTheme.typography.headlineMedium
            )
            Text("Sensor: ${state.localName}")
            Text("BLE Name: ${state.advertisedLocalName.ifBlank { state.bluetoothAddress ?: "Unknown" }}")
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(if (state.connected) "Connected" else "Not in range")
                Button(onClick = { onOpenSensorSettings(state.deviceKey) }) { Text("Device Settings") }
            }
            Text("Last update: ${state.lastSeenEpochSec?.let { Instant.now().epochSecond - it } ?: "--"}s ago")

            Card {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    ThermostatDial(
                        temperatureC = state.temperatureC,
                        lowThresholdC = state.lowThresholdC,
                        highThresholdC = state.highThresholdC,
                        status = state.thresholdStatus,
                    )
                    Text("Too Low: ${String.format("%.1f", state.lowThresholdC)}°C")
                    Text("Too High: ${String.format("%.1f", state.highThresholdC)}°C")
                    Text("Status: ${state.thresholdStatus}")
                    Text("Battery/VCC: ${Formatters.volts(state.vccVoltage)}")
                    Text("GPIO: ${state.gpioValue?.let { if (it != 0) "HIGH" else "LOW" } ?: "—"}")
                }
            }

            Card {
                val adv = state.rawAdvHex ?: "—"
                val truncated = if (advExpanded) adv else truncateText(adv, 220)
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text("Advertisement Data", style = MaterialTheme.typography.titleMedium)
                    Text("MAC: ${state.bluetoothAddress ?: "—"}")
                    if (state.companyIds.isNotEmpty()) {
                        val ids = state.companyIds.sorted().joinToString(", ") { String.format("0x%04X", it and 0xFFFF) }
                        Text("Company IDs: $ids")
                    }
                    Text("Last updated: ${state.lastSeenEpochSec?.let { Instant.now().epochSecond - it } ?: "--"}s ago")
                    Text("RAW: $truncated")
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                        if (adv.length > 220) {
                            TextButton(onClick = { advExpanded = !advExpanded }) {
                                Text(if (advExpanded) "Collapse" else "Expand")
                            }
                        }
                        IconButton(onClick = {
                            val payload = buildString {
                                append("MAC: ")
                                append(state.bluetoothAddress ?: "—")
                                append('\n')
                                if (state.companyIds.isNotEmpty()) {
                                    val ids = state.companyIds.sorted().joinToString(", ") { String.format("0x%04X", it and 0xFFFF) }
                                    append("Company IDs: ")
                                    append(ids)
                                    append('\n')
                                }
                                append("RAW: ")
                                append(state.rawAdvHex ?: "—")
                            }
                            clipboard.setText(AnnotatedString(payload))
                        }) {
                            Icon(Icons.Outlined.ContentCopy, contentDescription = "Copy advertisement data")
                        }
                    }
                }
            }

            Card {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text("Temperature History", style = MaterialTheme.typography.titleMedium)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        FilterChip(
                            selected = state.historyWindow == HistoryWindow.ONE_HOUR,
                            onClick = { viewModel.setHistoryWindow(HistoryWindow.ONE_HOUR) },
                            label = { Text("1h") }
                        )
                        FilterChip(
                            selected = state.historyWindow == HistoryWindow.TWENTY_FOUR_HOURS,
                            onClick = { viewModel.setHistoryWindow(HistoryWindow.TWENTY_FOUR_HOURS) },
                            label = { Text("24h") }
                        )
                        FilterChip(
                            selected = state.historyWindow == HistoryWindow.SEVEN_DAYS,
                            onClick = { viewModel.setHistoryWindow(HistoryWindow.SEVEN_DAYS) },
                            label = { Text("7d") }
                        )
                    }
                    if (!state.supportsTemperature) {
                        Text("Temperature not available for this device.")
                    } else {
                        TemperatureHistoryChart(
                            history = state.history,
                            lowThresholdC = state.lowThresholdC,
                            highThresholdC = state.highThresholdC,
                            historyWindow = state.historyWindow,
                        )
                    }
                }
            }
        }
    }
}

private fun truncateText(value: String, maxChars: Int): String {
    if (value.length <= maxChars) return value
    return value.take(maxChars) + "..."
}

@Composable
private fun ThermostatDial(
    temperatureC: Float?,
    lowThresholdC: Float,
    highThresholdC: Float,
    status: String,
) {
    val ringColor = when (status) {
        "Too Low" -> Color(0xFF2A7FFF)
        "Too High" -> Color(0xFFE53935)
        else -> Color(0xFF3FA34D)
    }
    val value = temperatureC ?: lowThresholdC
    val min = lowThresholdC - 10f
    val maxVal = highThresholdC + 10f
    val normalized = ((value - min) / max(1f, (maxVal - min))).coerceIn(0f, 1f)
    val sweep = 260f * normalized

    Box(
        modifier = Modifier.size(220.dp),
        contentAlignment = Alignment.Center,
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val stroke = 18.dp.toPx()
            val topLeft = Offset(stroke, stroke)
            val size = Size(this.size.width - stroke * 2, this.size.height - stroke * 2)
            drawArc(
                color = Color(0x33222222),
                startAngle = 140f,
                sweepAngle = 260f,
                useCenter = false,
                topLeft = topLeft,
                size = size,
                style = Stroke(width = stroke, cap = StrokeCap.Round),
            )
            drawArc(
                color = ringColor,
                startAngle = 140f,
                sweepAngle = sweep,
                useCenter = false,
                topLeft = topLeft,
                size = size,
                style = Stroke(width = stroke, cap = StrokeCap.Round),
            )
        }
        Text(
            text = temperatureC?.let { Formatters.temperature(it, TemperatureUnit.C) } ?: "N/A",
            style = MaterialTheme.typography.headlineMedium.copy(fontSize = 52.sp),
            color = MaterialTheme.colorScheme.onSurface,
            textAlign = TextAlign.Center,
        )
    }
}

@Composable
private fun TemperatureHistoryChart(
    history: List<TemperatureLogEntity>,
    lowThresholdC: Float,
    highThresholdC: Float,
    historyWindow: HistoryWindow,
) {
    if (history.size < 2) {
        Text("Waiting for more readings…")
        return
    }
    val values = history.map { it.temperatureC }
    val formatter = when (historyWindow) {
        HistoryWindow.ONE_HOUR -> DateTimeFormatter.ofPattern("HH:mm:ss")
        HistoryWindow.TWENTY_FOUR_HOURS -> DateTimeFormatter.ofPattern("HH:mm")
        HistoryWindow.SEVEN_DAYS -> DateTimeFormatter.ofPattern("MM-dd HH:mm")
    }
    val nowMs = Instant.now().toEpochMilli()
    val (axisStartMs, axisEndMs) = HistoryWindowing.axisBounds(
        window = historyWindow,
        nowEpochMs = nowMs,
        earliestSampleEpochMs = history.first().timestampEpochMs,
        latestSampleEpochMs = history.last().timestampEpochMs,
    )
    val startLabel = Instant.ofEpochMilli(axisStartMs).atZone(ZoneId.systemDefault()).format(formatter)
    val endLabel = Instant.ofEpochMilli(axisEndMs).atZone(ZoneId.systemDefault()).format(formatter)
    val gridColor = MaterialTheme.colorScheme.outline.copy(alpha = 0.35f)
    val labelColor = MaterialTheme.colorScheme.onSurface
    val lowColor = Color(0xFF2A7FFF)
    val highColor = Color(0xFFE53935)
    val normalPointColor = Color(0xFF64B5F6)
    val labelTextSizePx = with(LocalDensity.current) { 11.sp.toPx() }
    val scrollState = rememberScrollState()
    var xZoom by rememberSaveable(historyWindow) { mutableStateOf(1f) }
    val chartHeight = 240.dp
    val yAxisWidth = 62.dp
    val yLabelPaint = android.graphics.Paint().apply {
        isAntiAlias = true
        color = labelColor.toArgb()
        textSize = labelTextSizePx
        textAlign = android.graphics.Paint.Align.RIGHT
    }
    val xLabelPaint = android.graphics.Paint().apply {
        isAntiAlias = true
        color = labelColor.toArgb()
        textSize = labelTextSizePx
        textAlign = android.graphics.Paint.Align.CENTER
    }
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text("Zoom", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextButton(onClick = { xZoom = (xZoom / 1.25f).coerceAtLeast(0.5f) }) { Text("-") }
            Text("${(xZoom * 100).roundToInt()}%")
            TextButton(onClick = { xZoom = (xZoom * 1.25f).coerceAtMost(5f) }) { Text("+") }
        }
    }

    val topPad = 12.dp
    val bottomPad = 42.dp
    val min = 0f
    val observedMax = values.maxOrNull() ?: 1f
    val maxVal = max(5f, max(observedMax + 1f, highThresholdC + 1f))
    val range = max(0.1f, maxVal - min)
    fun yFor(value: Float, plotHeightPx: Float, topPadPx: Float): Float =
        topPadPx + plotHeightPx - ((value - min) / range) * plotHeightPx

    BoxWithConstraints(modifier = Modifier.fillMaxWidth()) {
        val plotAreaWidth = (maxWidth - yAxisWidth).coerceAtLeast(120.dp)
        Row(modifier = Modifier.fillMaxWidth()) {
            Canvas(
                modifier = Modifier
                    .width(yAxisWidth)
                    .height(chartHeight)
            ) {
                val topPadPx = topPad.toPx()
                val bottomPadPx = bottomPad.toPx()
                val plotHeight = (size.height - topPadPx - bottomPadPx).coerceAtLeast(1f)
                val yTicks = 5
                for (i in 0 until yTicks) {
                    val fraction = i / (yTicks - 1f)
                    val y = topPadPx + (plotHeight * (1f - fraction))
                    val tickValue = min + range * fraction
                    drawIntoCanvas { canvas ->
                        canvas.nativeCanvas.drawText(
                            "${tickValue.roundToInt()}°C",
                            size.width - 6f,
                            y + (labelTextSizePx / 2f),
                            yLabelPaint
                        )
                    }
                }
            }

            BoxWithConstraints(
                modifier = Modifier
                    .width(plotAreaWidth)
                    .height(chartHeight)
            ) {
            val density = LocalDensity.current
            val minPointSpacing = 24.dp
            val scaledSpacing = minPointSpacing * xZoom
            val widthFromPoints = ((history.size - 1).coerceAtLeast(1) * scaledSpacing.value).dp + 48.dp
            val chartWidth = widthFromPoints.coerceAtLeast(72.dp)
            val viewportWidthPx = with(density) { maxWidth.toPx() }
            val chartWidthPx = with(density) { chartWidth.toPx() }
            val leftPadPx = with(density) { 8.dp.toPx() }
            val rightPadPx = with(density) { 20.dp.toPx() }
            val latestTs = history.last().timestampEpochMs.toFloat()
            val axisRange = (axisEndMs.toFloat() - axisStartMs.toFloat()).coerceAtLeast(1f)
            val latestFraction = ((latestTs - axisStartMs.toFloat()) / axisRange).coerceIn(0f, 1f)
            val plotWidthPx = (chartWidthPx - leftPadPx - rightPadPx).coerceAtLeast(1f)
            val latestX = leftPadPx + (plotWidthPx * latestFraction)
            LaunchedEffect(xZoom, historyWindow, history.last().timestampEpochMs, chartWidthPx, viewportWidthPx) {
                withFrameNanos { }
                val centered = (latestX - (viewportWidthPx / 2f)).toInt()
                val target = centered.coerceIn(0, scrollState.maxValue)
                scrollState.scrollTo(target)
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(scrollState)
            ) {
                Canvas(
                    modifier = Modifier
                        .width(chartWidth)
                        .height(chartHeight)
                ) {
            val leftPad = 8.dp.toPx()
            val rightPad = 20.dp.toPx()
            val topPadPx = topPad.toPx()
            val bottomPadPx = bottomPad.toPx()
            val plotWidth = (size.width - leftPad - rightPad).coerceAtLeast(1f)
            val plotHeight = (size.height - topPadPx - bottomPadPx).coerceAtLeast(1f)
            val minTs = axisStartMs.toFloat()
            val maxTs = axisEndMs.toFloat()
            val tsRange = (maxTs - minTs).coerceAtLeast(1f)
            fun yPlot(value: Float): Float = yFor(value, plotHeight, topPadPx)
            fun xFor(timestampMs: Long): Float {
                val fraction = ((timestampMs.toFloat() - minTs) / tsRange).coerceIn(0f, 1f)
                return leftPad + plotWidth * fraction
            }

            val yTicks = 5
            for (i in 0 until yTicks) {
                val fraction = i / (yTicks - 1f)
                val y = topPadPx + (plotHeight * (1f - fraction))
                drawLine(
                    color = gridColor,
                    start = Offset(leftPad, y),
                    end = Offset(leftPad + plotWidth, y),
                    strokeWidth = 1f,
                )
            }

            if (lowThresholdC in min..maxVal) {
                val lowY = yPlot(lowThresholdC)
                drawLine(
                    color = lowColor.copy(alpha = 0.75f),
                    start = Offset(leftPad, lowY),
                    end = Offset(leftPad + plotWidth, lowY),
                    strokeWidth = 2f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 8f), 0f),
                )
            }
            if (highThresholdC in min..maxVal) {
                val highY = yPlot(highThresholdC)
                drawLine(
                    color = highColor.copy(alpha = 0.75f),
                    start = Offset(leftPad, highY),
                    end = Offset(leftPad + plotWidth, highY),
                    strokeWidth = 2f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 8f), 0f),
                )
            }

            for (i in 1 until values.size) {
                val x1 = xFor(history[i - 1].timestampEpochMs)
                val x2 = xFor(history[i].timestampEpochMs)
                val y1 = yPlot(values[i - 1])
                val y2 = yPlot(values[i])
                drawLine(
                    color = Color(0xFF1565C0),
                    start = Offset(x1, y1),
                    end = Offset(x2, y2),
                    strokeWidth = 3f,
                )
            }
            for (i in values.indices) {
                val x = xFor(history[i].timestampEpochMs)
                val y = yPlot(values[i])
                val pointColor = when {
                    values[i] < lowThresholdC -> lowColor
                    values[i] > highThresholdC -> highColor
                    else -> normalPointColor
                }
                drawCircle(
                    color = pointColor,
                    radius = 3.8.dp.toPx(),
                    center = Offset(x, y),
                )
            }
            val lastX = xFor(history.last().timestampEpochMs)
            val lastY = yPlot(values.last())
            drawCircle(
                color = Color(0xFFFFC107),
                radius = 5.2.dp.toPx(),
                center = Offset(lastX, lastY),
            )

            val xTickCount = when (historyWindow) {
                HistoryWindow.ONE_HOUR -> 4
                HistoryWindow.TWENTY_FOUR_HOURS -> 5
                HistoryWindow.SEVEN_DAYS -> 6
            }
            for (i in 0 until xTickCount) {
                val fraction = if (xTickCount == 1) 0f else i / (xTickCount - 1f)
                val ts = (minTs + tsRange * fraction).toLong()
                val x = leftPad + plotWidth * fraction
                val label = Instant.ofEpochMilli(ts)
                    .atZone(ZoneId.systemDefault())
                    .format(formatter)
                drawIntoCanvas { canvas ->
                    canvas.nativeCanvas.drawText(
                        label,
                        x,
                        topPadPx + plotHeight + (labelTextSizePx * 1.8f),
                        xLabelPaint
                    )
                }
            }
        }
    }
        }
    }
    }
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text("From $startLabel", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text("To $endLabel", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Preview(showBackground = true)
@Composable
private fun ThermostatDialPreview() {
    ThermostatDial(
        temperatureC = 24.6f,
        lowThresholdC = 18f,
        highThresholdC = 28f,
        status = "Normal",
    )
}

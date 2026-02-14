package com.inplaytech.nanobeaconthermostat.ui

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.inplaytech.nanobeaconthermostat.app.AppContainer
import com.inplaytech.nanobeaconthermostat.ui.addsensor.AddSensorEntryScreen
import com.inplaytech.nanobeaconthermostat.ui.addsensor.AddSensorScreen
import com.inplaytech.nanobeaconthermostat.ui.addsensor.AddSensorViewModel
import com.inplaytech.nanobeaconthermostat.ui.dashboard.DashboardScreen
import com.inplaytech.nanobeaconthermostat.ui.dashboard.DashboardViewModel
import com.inplaytech.nanobeaconthermostat.ui.detail.DeviceDetailScreen
import com.inplaytech.nanobeaconthermostat.ui.detail.DeviceDetailViewModel
import com.inplaytech.nanobeaconthermostat.ui.importcfg.ImportConfigPreviewScreen
import com.inplaytech.nanobeaconthermostat.ui.importcfg.ImportConfigPreviewViewModel
import com.inplaytech.nanobeaconthermostat.ui.navigation.Routes
import com.inplaytech.nanobeaconthermostat.ui.onboarding.OnboardingScreen
import com.inplaytech.nanobeaconthermostat.ui.onboarding.OnboardingViewModel
import com.inplaytech.nanobeaconthermostat.ui.qr.AddByQrScreen
import com.inplaytech.nanobeaconthermostat.ui.qr.AddByQrViewModel
import com.inplaytech.nanobeaconthermostat.ui.sensorsettings.SensorSettingsScreen
import com.inplaytech.nanobeaconthermostat.ui.sensorsettings.SensorSettingsViewModel
import com.inplaytech.nanobeaconthermostat.ui.settings.AboutScreen
import com.inplaytech.nanobeaconthermostat.ui.settings.SettingsScreen
import com.inplaytech.nanobeaconthermostat.ui.settings.SettingsViewModel
import com.inplaytech.nanobeaconthermostat.domain.parser.CfgImportParser
import com.inplaytech.nanobeaconthermostat.util.BluetoothPermissions
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

@Composable
fun NanoBeaconRoot(appContainer: AppContainer) {
    val navController = rememberNavController()
    val context = LocalContext.current
    val ioScope = remember { CoroutineScope(Dispatchers.IO) }
    var pendingPermissionAction by remember { mutableStateOf<(() -> Unit)?>(null) }

    val permissionsLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestMultiplePermissions(),
        onResult = { result ->
            val granted = BluetoothPermissions.requiredPermissions().all { permission ->
                result[permission] == true || BluetoothPermissions.hasRequiredPermissions(context)
            }
            if (granted) {
                appContainer.bleObserverManager.setAppForeground(true)
                pendingPermissionAction?.invoke()
            } else {
                Toast.makeText(context, "Nearby devices permission required to scan", Toast.LENGTH_LONG).show()
            }
            pendingPermissionAction = null
        },
    )
    val cfgPickerLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        ioScope.launch {
            val text = context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() } ?: return@launch
            val name = uri.lastPathSegment?.substringAfterLast('/') ?: "import.cfg"
            val spec = CfgImportParser.parse(name, text)
            appContainer.importConfigSessionRepository.setSpec(spec)
            launch(Dispatchers.Main) {
                navController.navigate(Routes.ImportConfigPreview.route)
            }
        }
    }

    fun runAfterBlePermission(action: () -> Unit) {
        if (BluetoothPermissions.hasRequiredPermissions(context)) {
            appContainer.bleObserverManager.setAppForeground(true)
            action()
        } else {
            pendingPermissionAction = action
            permissionsLauncher.launch(BluetoothPermissions.requiredPermissions())
        }
    }

    Surface(modifier = Modifier.fillMaxSize()) {
        val onboardingViewModel = remember {
            OnboardingViewModel(appContainer.appPreferencesRepository)
        }
        val onboardingPrefs by onboardingViewModel.prefs.collectAsState()
        val startDestination = if (onboardingPrefs.onboardingCompleted) Routes.Dashboard.route else Routes.Onboarding.route

        NavHost(navController = navController, startDestination = startDestination) {
            composable(Routes.Onboarding.route) {
                OnboardingScreen(
                    onAddSensor = {
                        onboardingViewModel.completeOnboarding()
                        runAfterBlePermission {
                            navController.navigate(Routes.AddSensor.route)
                        }
                    }
                )
            }
            composable(Routes.Dashboard.route) {
                val vm = remember {
                    DashboardViewModel(appContainer.deviceRepository, appContainer.appPreferencesRepository, appContainer.bleObserverManager)
                }
                DashboardScreen(
                    viewModel = vm,
                    onAddSensor = {
                        runAfterBlePermission {
                            navController.navigate(Routes.AddSensor.route)
                        }
                    },
                    onOpenSettings = { navController.navigate(Routes.Settings.route) },
                    onOpenDetail = { navController.navigate(Routes.Detail.create(it)) },
                    onOpenSensorSettings = { navController.navigate(Routes.SensorSettings.create(it)) },
                    onOpenBluetoothSettings = {
                        context.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                )
            }
            composable(Routes.AddSensor.route) {
                AddSensorEntryScreen(
                    onScanQr = { navController.navigate(Routes.QrScanner.route) },
                    onImportConfig = { cfgPickerLauncher.launch(arrayOf("*/*")) },
                    onManualEntry = {
                        runAfterBlePermission {
                            navController.navigate(Routes.AddSensorManual.route)
                        }
                    },
                    onDone = { navController.popBackStack() },
                )
            }
            composable(Routes.AddSensorManual.route) {
                val vm = remember {
                    AddSensorViewModel(appContainer.deviceRepository, appContainer.appPreferencesRepository, appContainer.bleObserverManager)
                }
                AddSensorScreen(
                    viewModel = vm,
                    onBack = { navController.popBackStack() },
                    onOpenBluetoothSettings = {
                        context.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                )
            }
            composable(
                route = Routes.Detail.route,
                arguments = listOf(navArgument("deviceKey") { type = NavType.StringType }),
            ) { backStackEntry ->
                val key = Uri.decode(backStackEntry.arguments?.getString("deviceKey").orEmpty())
                val vm = remember(key) { DeviceDetailViewModel(key, appContainer.deviceRepository, appContainer.bleObserverManager) }
                DeviceDetailScreen(
                    viewModel = vm,
                    onOpenSensorSettings = { navController.navigate(Routes.SensorSettings.create(it)) },
                )
            }
            composable(
                route = Routes.SensorSettings.route,
                arguments = listOf(navArgument("deviceKey") { type = NavType.StringType }),
            ) { backStackEntry ->
                val key = Uri.decode(backStackEntry.arguments?.getString("deviceKey").orEmpty())
                val vm = remember(key) { SensorSettingsViewModel(key, appContainer.deviceRepository) }
                SensorSettingsScreen(
                    viewModel = vm,
                    onDone = { navController.popBackStack() },
                )
            }
            composable(Routes.Settings.route) {
                val vm = remember { SettingsViewModel(appContainer.appPreferencesRepository) }
                SettingsScreen(
                    viewModel = vm,
                    onOpenAbout = { navController.navigate(Routes.About.route) },
                    onAddByQr = { navController.navigate(Routes.QrScanner.route) },
                    onImportCfg = { cfgPickerLauncher.launch(arrayOf("*/*")) },
                )
            }
            composable(Routes.QrScanner.route) {
                val vm = remember {
                    AddByQrViewModel(
                        bleObserverManager = appContainer.bleObserverManager,
                        appPreferencesRepository = appContainer.appPreferencesRepository,
                        deviceRepository = appContainer.deviceRepository,
                    )
                }
                AddByQrScreen(
                    viewModel = vm,
                    onDone = { navController.popBackStack() },
                    onAdded = { deviceKey ->
                        navController.navigate(Routes.SensorSettings.create(deviceKey))
                    }
                )
            }
            composable(Routes.AddByQr.route) {
                val vm = remember {
                    AddByQrViewModel(
                        bleObserverManager = appContainer.bleObserverManager,
                        appPreferencesRepository = appContainer.appPreferencesRepository,
                        deviceRepository = appContainer.deviceRepository,
                    )
                }
                AddByQrScreen(
                    viewModel = vm,
                    onDone = { navController.popBackStack() },
                    onAdded = { deviceKey ->
                        navController.navigate(Routes.SensorSettings.create(deviceKey))
                    }
                )
            }
            composable(Routes.ImportConfigPreview.route) {
                val vm = remember {
                    ImportConfigPreviewViewModel(
                        deviceRepository = appContainer.deviceRepository,
                        bleObserverManager = appContainer.bleObserverManager,
                        sessionRepository = appContainer.importConfigSessionRepository,
                    )
                }
                ImportConfigPreviewScreen(
                    viewModel = vm,
                    onDone = { navController.popBackStack() },
                    onAssigned = { assignedKey ->
                        if (assignedKey.isNotBlank()) {
                            navController.popBackStack(Routes.Dashboard.route, inclusive = false)
                        } else {
                            navController.popBackStack()
                        }
                    },
                )
            }
            composable(Routes.About.route) {
                AboutScreen()
            }
        }
    }
}

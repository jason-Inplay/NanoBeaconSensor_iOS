package com.inplaytech.nanobeaconthermostat.app

import android.app.Application
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.ProcessLifecycleOwner
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import timber.log.Timber

class NanoBeaconApp : Application(), DefaultLifecycleObserver {
    lateinit var container: AppContainer
        private set

    private val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    override fun onCreate() {
        super<Application>.onCreate()
        Timber.plant(Timber.DebugTree())
        container = AppContainer(this)
        ProcessLifecycleOwner.get().lifecycle.addObserver(this)

        appScope.launch {
            container.appPreferencesRepository.preferences.collectLatest {
                container.bleObserverManager.updatePreferences(it)
            }
        }
    }

    override fun onStart(owner: LifecycleOwner) {
        container.bleObserverManager.setAppForeground(true)
    }

    override fun onStop(owner: LifecycleOwner) {
        container.bleObserverManager.setAppForeground(false)
    }
}

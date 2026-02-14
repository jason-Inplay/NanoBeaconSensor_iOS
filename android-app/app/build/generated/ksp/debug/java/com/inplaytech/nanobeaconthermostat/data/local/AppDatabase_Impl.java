package com.inplaytech.nanobeaconthermostat.data.local;

import androidx.annotation.NonNull;
import androidx.room.DatabaseConfiguration;
import androidx.room.InvalidationTracker;
import androidx.room.RoomDatabase;
import androidx.room.RoomOpenHelper;
import androidx.room.migration.AutoMigrationSpec;
import androidx.room.migration.Migration;
import androidx.room.util.DBUtil;
import androidx.room.util.TableInfo;
import androidx.sqlite.db.SupportSQLiteDatabase;
import androidx.sqlite.db.SupportSQLiteOpenHelper;
import java.lang.Class;
import java.lang.Override;
import java.lang.String;
import java.lang.SuppressWarnings;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import javax.annotation.processing.Generated;

@Generated("androidx.room.RoomProcessor")
@SuppressWarnings({"unchecked", "deprecation"})
public final class AppDatabase_Impl extends AppDatabase {
  private volatile DeviceProfileDao _deviceProfileDao;

  private volatile AddedSensorDao _addedSensorDao;

  private volatile TemperatureLogDao _temperatureLogDao;

  @Override
  @NonNull
  protected SupportSQLiteOpenHelper createOpenHelper(@NonNull final DatabaseConfiguration config) {
    final SupportSQLiteOpenHelper.Callback _openCallback = new RoomOpenHelper(config, new RoomOpenHelper.Delegate(5) {
      @Override
      public void createAllTables(@NonNull final SupportSQLiteDatabase db) {
        db.execSQL("CREATE TABLE IF NOT EXISTS `device_profiles` (`deviceKey` TEXT NOT NULL, `localName` TEXT NOT NULL, `customName` TEXT NOT NULL, `importAdvSetId` INTEGER, `importCompanyId` INTEGER, `importRemainingPrefixHex` TEXT, `importExpectedMinLen` INTEGER, `companyIdFilterEnabled` INTEGER NOT NULL, `companyIdValue` INTEGER NOT NULL, `localNameFilterEnabled` INTEGER NOT NULL, `localNameValue` TEXT NOT NULL, `tempDataOffset` INTEGER NOT NULL, `tempDataLength` INTEGER NOT NULL, `tempSlope` REAL NOT NULL, `tempOffset` REAL NOT NULL, `vccDataOffset` INTEGER NOT NULL, `vccDataLength` INTEGER NOT NULL, `vccScale` REAL, `gpioDataOffset` INTEGER NOT NULL, `gpioDataLength` INTEGER NOT NULL, `temperatureLittleEndian` INTEGER NOT NULL, `lowThresholdC` REAL NOT NULL, `highThresholdC` REAL NOT NULL, `unitPreference` TEXT NOT NULL, PRIMARY KEY(`deviceKey`))");
        db.execSQL("CREATE TABLE IF NOT EXISTS `added_sensors` (`deviceKey` TEXT NOT NULL, `macAddress` TEXT, `localName` TEXT NOT NULL, `customName` TEXT NOT NULL, `expectedLocalName` TEXT, `displayName` TEXT, `configFileName` TEXT, `expectedBdAddress` TEXT, `isBDProvisioned` INTEGER NOT NULL, `bdMatchEndianness` TEXT, `tempDataOffset` INTEGER, `tempDataLength` INTEGER, `vccDataOffset` INTEGER, `vccDataLength` INTEGER, `vccScale` REAL, `gpioDataOffset` INTEGER, `gpioDataLength` INTEGER, `createdAtEpochMs` INTEGER NOT NULL, `lastTemperatureC` REAL, `lastVccVoltage` REAL, `lastGpioValue` INTEGER, `lastSeenEpochMs` INTEGER, PRIMARY KEY(`deviceKey`))");
        db.execSQL("CREATE TABLE IF NOT EXISTS `temperature_logs` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `deviceKey` TEXT NOT NULL, `timestampEpochMs` INTEGER NOT NULL, `temperatureC` REAL NOT NULL)");
        db.execSQL("CREATE TABLE IF NOT EXISTS room_master_table (id INTEGER PRIMARY KEY,identity_hash TEXT)");
        db.execSQL("INSERT OR REPLACE INTO room_master_table (id,identity_hash) VALUES(42, 'f9b4ad687f06d02066863685b96d822f')");
      }

      @Override
      public void dropAllTables(@NonNull final SupportSQLiteDatabase db) {
        db.execSQL("DROP TABLE IF EXISTS `device_profiles`");
        db.execSQL("DROP TABLE IF EXISTS `added_sensors`");
        db.execSQL("DROP TABLE IF EXISTS `temperature_logs`");
        final List<? extends RoomDatabase.Callback> _callbacks = mCallbacks;
        if (_callbacks != null) {
          for (RoomDatabase.Callback _callback : _callbacks) {
            _callback.onDestructiveMigration(db);
          }
        }
      }

      @Override
      public void onCreate(@NonNull final SupportSQLiteDatabase db) {
        final List<? extends RoomDatabase.Callback> _callbacks = mCallbacks;
        if (_callbacks != null) {
          for (RoomDatabase.Callback _callback : _callbacks) {
            _callback.onCreate(db);
          }
        }
      }

      @Override
      public void onOpen(@NonNull final SupportSQLiteDatabase db) {
        mDatabase = db;
        internalInitInvalidationTracker(db);
        final List<? extends RoomDatabase.Callback> _callbacks = mCallbacks;
        if (_callbacks != null) {
          for (RoomDatabase.Callback _callback : _callbacks) {
            _callback.onOpen(db);
          }
        }
      }

      @Override
      public void onPreMigrate(@NonNull final SupportSQLiteDatabase db) {
        DBUtil.dropFtsSyncTriggers(db);
      }

      @Override
      public void onPostMigrate(@NonNull final SupportSQLiteDatabase db) {
      }

      @Override
      @NonNull
      public RoomOpenHelper.ValidationResult onValidateSchema(
          @NonNull final SupportSQLiteDatabase db) {
        final HashMap<String, TableInfo.Column> _columnsDeviceProfiles = new HashMap<String, TableInfo.Column>(24);
        _columnsDeviceProfiles.put("deviceKey", new TableInfo.Column("deviceKey", "TEXT", true, 1, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("localName", new TableInfo.Column("localName", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("customName", new TableInfo.Column("customName", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("importAdvSetId", new TableInfo.Column("importAdvSetId", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("importCompanyId", new TableInfo.Column("importCompanyId", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("importRemainingPrefixHex", new TableInfo.Column("importRemainingPrefixHex", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("importExpectedMinLen", new TableInfo.Column("importExpectedMinLen", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("companyIdFilterEnabled", new TableInfo.Column("companyIdFilterEnabled", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("companyIdValue", new TableInfo.Column("companyIdValue", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("localNameFilterEnabled", new TableInfo.Column("localNameFilterEnabled", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("localNameValue", new TableInfo.Column("localNameValue", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("tempDataOffset", new TableInfo.Column("tempDataOffset", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("tempDataLength", new TableInfo.Column("tempDataLength", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("tempSlope", new TableInfo.Column("tempSlope", "REAL", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("tempOffset", new TableInfo.Column("tempOffset", "REAL", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("vccDataOffset", new TableInfo.Column("vccDataOffset", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("vccDataLength", new TableInfo.Column("vccDataLength", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("vccScale", new TableInfo.Column("vccScale", "REAL", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("gpioDataOffset", new TableInfo.Column("gpioDataOffset", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("gpioDataLength", new TableInfo.Column("gpioDataLength", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("temperatureLittleEndian", new TableInfo.Column("temperatureLittleEndian", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("lowThresholdC", new TableInfo.Column("lowThresholdC", "REAL", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("highThresholdC", new TableInfo.Column("highThresholdC", "REAL", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsDeviceProfiles.put("unitPreference", new TableInfo.Column("unitPreference", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        final HashSet<TableInfo.ForeignKey> _foreignKeysDeviceProfiles = new HashSet<TableInfo.ForeignKey>(0);
        final HashSet<TableInfo.Index> _indicesDeviceProfiles = new HashSet<TableInfo.Index>(0);
        final TableInfo _infoDeviceProfiles = new TableInfo("device_profiles", _columnsDeviceProfiles, _foreignKeysDeviceProfiles, _indicesDeviceProfiles);
        final TableInfo _existingDeviceProfiles = TableInfo.read(db, "device_profiles");
        if (!_infoDeviceProfiles.equals(_existingDeviceProfiles)) {
          return new RoomOpenHelper.ValidationResult(false, "device_profiles(com.inplaytech.nanobeaconthermostat.data.local.DeviceProfileEntity).\n"
                  + " Expected:\n" + _infoDeviceProfiles + "\n"
                  + " Found:\n" + _existingDeviceProfiles);
        }
        final HashMap<String, TableInfo.Column> _columnsAddedSensors = new HashMap<String, TableInfo.Column>(22);
        _columnsAddedSensors.put("deviceKey", new TableInfo.Column("deviceKey", "TEXT", true, 1, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("macAddress", new TableInfo.Column("macAddress", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("localName", new TableInfo.Column("localName", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("customName", new TableInfo.Column("customName", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("expectedLocalName", new TableInfo.Column("expectedLocalName", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("displayName", new TableInfo.Column("displayName", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("configFileName", new TableInfo.Column("configFileName", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("expectedBdAddress", new TableInfo.Column("expectedBdAddress", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("isBDProvisioned", new TableInfo.Column("isBDProvisioned", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("bdMatchEndianness", new TableInfo.Column("bdMatchEndianness", "TEXT", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("tempDataOffset", new TableInfo.Column("tempDataOffset", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("tempDataLength", new TableInfo.Column("tempDataLength", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("vccDataOffset", new TableInfo.Column("vccDataOffset", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("vccDataLength", new TableInfo.Column("vccDataLength", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("vccScale", new TableInfo.Column("vccScale", "REAL", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("gpioDataOffset", new TableInfo.Column("gpioDataOffset", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("gpioDataLength", new TableInfo.Column("gpioDataLength", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("createdAtEpochMs", new TableInfo.Column("createdAtEpochMs", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("lastTemperatureC", new TableInfo.Column("lastTemperatureC", "REAL", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("lastVccVoltage", new TableInfo.Column("lastVccVoltage", "REAL", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("lastGpioValue", new TableInfo.Column("lastGpioValue", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsAddedSensors.put("lastSeenEpochMs", new TableInfo.Column("lastSeenEpochMs", "INTEGER", false, 0, null, TableInfo.CREATED_FROM_ENTITY));
        final HashSet<TableInfo.ForeignKey> _foreignKeysAddedSensors = new HashSet<TableInfo.ForeignKey>(0);
        final HashSet<TableInfo.Index> _indicesAddedSensors = new HashSet<TableInfo.Index>(0);
        final TableInfo _infoAddedSensors = new TableInfo("added_sensors", _columnsAddedSensors, _foreignKeysAddedSensors, _indicesAddedSensors);
        final TableInfo _existingAddedSensors = TableInfo.read(db, "added_sensors");
        if (!_infoAddedSensors.equals(_existingAddedSensors)) {
          return new RoomOpenHelper.ValidationResult(false, "added_sensors(com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity).\n"
                  + " Expected:\n" + _infoAddedSensors + "\n"
                  + " Found:\n" + _existingAddedSensors);
        }
        final HashMap<String, TableInfo.Column> _columnsTemperatureLogs = new HashMap<String, TableInfo.Column>(4);
        _columnsTemperatureLogs.put("id", new TableInfo.Column("id", "INTEGER", true, 1, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsTemperatureLogs.put("deviceKey", new TableInfo.Column("deviceKey", "TEXT", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsTemperatureLogs.put("timestampEpochMs", new TableInfo.Column("timestampEpochMs", "INTEGER", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        _columnsTemperatureLogs.put("temperatureC", new TableInfo.Column("temperatureC", "REAL", true, 0, null, TableInfo.CREATED_FROM_ENTITY));
        final HashSet<TableInfo.ForeignKey> _foreignKeysTemperatureLogs = new HashSet<TableInfo.ForeignKey>(0);
        final HashSet<TableInfo.Index> _indicesTemperatureLogs = new HashSet<TableInfo.Index>(0);
        final TableInfo _infoTemperatureLogs = new TableInfo("temperature_logs", _columnsTemperatureLogs, _foreignKeysTemperatureLogs, _indicesTemperatureLogs);
        final TableInfo _existingTemperatureLogs = TableInfo.read(db, "temperature_logs");
        if (!_infoTemperatureLogs.equals(_existingTemperatureLogs)) {
          return new RoomOpenHelper.ValidationResult(false, "temperature_logs(com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogEntity).\n"
                  + " Expected:\n" + _infoTemperatureLogs + "\n"
                  + " Found:\n" + _existingTemperatureLogs);
        }
        return new RoomOpenHelper.ValidationResult(true, null);
      }
    }, "f9b4ad687f06d02066863685b96d822f", "90cb7d50377545f35f8a82afda798ea3");
    final SupportSQLiteOpenHelper.Configuration _sqliteConfig = SupportSQLiteOpenHelper.Configuration.builder(config.context).name(config.name).callback(_openCallback).build();
    final SupportSQLiteOpenHelper _helper = config.sqliteOpenHelperFactory.create(_sqliteConfig);
    return _helper;
  }

  @Override
  @NonNull
  protected InvalidationTracker createInvalidationTracker() {
    final HashMap<String, String> _shadowTablesMap = new HashMap<String, String>(0);
    final HashMap<String, Set<String>> _viewTables = new HashMap<String, Set<String>>(0);
    return new InvalidationTracker(this, _shadowTablesMap, _viewTables, "device_profiles","added_sensors","temperature_logs");
  }

  @Override
  public void clearAllTables() {
    super.assertNotMainThread();
    final SupportSQLiteDatabase _db = super.getOpenHelper().getWritableDatabase();
    try {
      super.beginTransaction();
      _db.execSQL("DELETE FROM `device_profiles`");
      _db.execSQL("DELETE FROM `added_sensors`");
      _db.execSQL("DELETE FROM `temperature_logs`");
      super.setTransactionSuccessful();
    } finally {
      super.endTransaction();
      _db.query("PRAGMA wal_checkpoint(FULL)").close();
      if (!_db.inTransaction()) {
        _db.execSQL("VACUUM");
      }
    }
  }

  @Override
  @NonNull
  protected Map<Class<?>, List<Class<?>>> getRequiredTypeConverters() {
    final HashMap<Class<?>, List<Class<?>>> _typeConvertersMap = new HashMap<Class<?>, List<Class<?>>>();
    _typeConvertersMap.put(DeviceProfileDao.class, DeviceProfileDao_Impl.getRequiredConverters());
    _typeConvertersMap.put(AddedSensorDao.class, AddedSensorDao_Impl.getRequiredConverters());
    _typeConvertersMap.put(TemperatureLogDao.class, TemperatureLogDao_Impl.getRequiredConverters());
    return _typeConvertersMap;
  }

  @Override
  @NonNull
  public Set<Class<? extends AutoMigrationSpec>> getRequiredAutoMigrationSpecs() {
    final HashSet<Class<? extends AutoMigrationSpec>> _autoMigrationSpecsSet = new HashSet<Class<? extends AutoMigrationSpec>>();
    return _autoMigrationSpecsSet;
  }

  @Override
  @NonNull
  public List<Migration> getAutoMigrations(
      @NonNull final Map<Class<? extends AutoMigrationSpec>, AutoMigrationSpec> autoMigrationSpecs) {
    final List<Migration> _autoMigrations = new ArrayList<Migration>();
    return _autoMigrations;
  }

  @Override
  public DeviceProfileDao deviceProfileDao() {
    if (_deviceProfileDao != null) {
      return _deviceProfileDao;
    } else {
      synchronized(this) {
        if(_deviceProfileDao == null) {
          _deviceProfileDao = new DeviceProfileDao_Impl(this);
        }
        return _deviceProfileDao;
      }
    }
  }

  @Override
  public AddedSensorDao addedSensorDao() {
    if (_addedSensorDao != null) {
      return _addedSensorDao;
    } else {
      synchronized(this) {
        if(_addedSensorDao == null) {
          _addedSensorDao = new AddedSensorDao_Impl(this);
        }
        return _addedSensorDao;
      }
    }
  }

  @Override
  public TemperatureLogDao temperatureLogDao() {
    if (_temperatureLogDao != null) {
      return _temperatureLogDao;
    } else {
      synchronized(this) {
        if(_temperatureLogDao == null) {
          _temperatureLogDao = new TemperatureLogDao_Impl(this);
        }
        return _temperatureLogDao;
      }
    }
  }
}

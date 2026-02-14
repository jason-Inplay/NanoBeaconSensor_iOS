package com.inplaytech.nanobeaconthermostat.data.local;

import android.database.Cursor;
import android.os.CancellationSignal;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.room.CoroutinesRoom;
import androidx.room.EntityInsertionAdapter;
import androidx.room.RoomDatabase;
import androidx.room.RoomSQLiteQuery;
import androidx.room.util.CursorUtil;
import androidx.room.util.DBUtil;
import androidx.sqlite.db.SupportSQLiteStatement;
import java.lang.Class;
import java.lang.Exception;
import java.lang.Float;
import java.lang.Integer;
import java.lang.Object;
import java.lang.Override;
import java.lang.String;
import java.lang.SuppressWarnings;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.Callable;
import javax.annotation.processing.Generated;
import kotlin.Unit;
import kotlin.coroutines.Continuation;
import kotlinx.coroutines.flow.Flow;

@Generated("androidx.room.RoomProcessor")
@SuppressWarnings({"unchecked", "deprecation"})
public final class DeviceProfileDao_Impl implements DeviceProfileDao {
  private final RoomDatabase __db;

  private final EntityInsertionAdapter<DeviceProfileEntity> __insertionAdapterOfDeviceProfileEntity;

  public DeviceProfileDao_Impl(@NonNull final RoomDatabase __db) {
    this.__db = __db;
    this.__insertionAdapterOfDeviceProfileEntity = new EntityInsertionAdapter<DeviceProfileEntity>(__db) {
      @Override
      @NonNull
      protected String createQuery() {
        return "INSERT OR REPLACE INTO `device_profiles` (`deviceKey`,`localName`,`customName`,`importAdvSetId`,`importCompanyId`,`importRemainingPrefixHex`,`importExpectedMinLen`,`companyIdFilterEnabled`,`companyIdValue`,`localNameFilterEnabled`,`localNameValue`,`tempDataOffset`,`tempDataLength`,`tempSlope`,`tempOffset`,`vccDataOffset`,`vccDataLength`,`vccScale`,`gpioDataOffset`,`gpioDataLength`,`temperatureLittleEndian`,`lowThresholdC`,`highThresholdC`,`unitPreference`) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)";
      }

      @Override
      protected void bind(@NonNull final SupportSQLiteStatement statement,
          @NonNull final DeviceProfileEntity entity) {
        statement.bindString(1, entity.getDeviceKey());
        statement.bindString(2, entity.getLocalName());
        statement.bindString(3, entity.getCustomName());
        if (entity.getImportAdvSetId() == null) {
          statement.bindNull(4);
        } else {
          statement.bindLong(4, entity.getImportAdvSetId());
        }
        if (entity.getImportCompanyId() == null) {
          statement.bindNull(5);
        } else {
          statement.bindLong(5, entity.getImportCompanyId());
        }
        if (entity.getImportRemainingPrefixHex() == null) {
          statement.bindNull(6);
        } else {
          statement.bindString(6, entity.getImportRemainingPrefixHex());
        }
        if (entity.getImportExpectedMinLen() == null) {
          statement.bindNull(7);
        } else {
          statement.bindLong(7, entity.getImportExpectedMinLen());
        }
        final int _tmp = entity.getCompanyIdFilterEnabled() ? 1 : 0;
        statement.bindLong(8, _tmp);
        statement.bindLong(9, entity.getCompanyIdValue());
        final int _tmp_1 = entity.getLocalNameFilterEnabled() ? 1 : 0;
        statement.bindLong(10, _tmp_1);
        statement.bindString(11, entity.getLocalNameValue());
        statement.bindLong(12, entity.getTempDataOffset());
        statement.bindLong(13, entity.getTempDataLength());
        statement.bindDouble(14, entity.getTempSlope());
        statement.bindDouble(15, entity.getTempOffset());
        statement.bindLong(16, entity.getVccDataOffset());
        statement.bindLong(17, entity.getVccDataLength());
        if (entity.getVccScale() == null) {
          statement.bindNull(18);
        } else {
          statement.bindDouble(18, entity.getVccScale());
        }
        statement.bindLong(19, entity.getGpioDataOffset());
        statement.bindLong(20, entity.getGpioDataLength());
        final int _tmp_2 = entity.getTemperatureLittleEndian() ? 1 : 0;
        statement.bindLong(21, _tmp_2);
        statement.bindDouble(22, entity.getLowThresholdC());
        statement.bindDouble(23, entity.getHighThresholdC());
        statement.bindString(24, entity.getUnitPreference());
      }
    };
  }

  @Override
  public Object upsert(final DeviceProfileEntity profile,
      final Continuation<? super Unit> $completion) {
    return CoroutinesRoom.execute(__db, true, new Callable<Unit>() {
      @Override
      @NonNull
      public Unit call() throws Exception {
        __db.beginTransaction();
        try {
          __insertionAdapterOfDeviceProfileEntity.insert(profile);
          __db.setTransactionSuccessful();
          return Unit.INSTANCE;
        } finally {
          __db.endTransaction();
        }
      }
    }, $completion);
  }

  @Override
  public Flow<List<DeviceProfileEntity>> observeAll() {
    final String _sql = "SELECT * FROM device_profiles";
    final RoomSQLiteQuery _statement = RoomSQLiteQuery.acquire(_sql, 0);
    return CoroutinesRoom.createFlow(__db, false, new String[] {"device_profiles"}, new Callable<List<DeviceProfileEntity>>() {
      @Override
      @NonNull
      public List<DeviceProfileEntity> call() throws Exception {
        final Cursor _cursor = DBUtil.query(__db, _statement, false, null);
        try {
          final int _cursorIndexOfDeviceKey = CursorUtil.getColumnIndexOrThrow(_cursor, "deviceKey");
          final int _cursorIndexOfLocalName = CursorUtil.getColumnIndexOrThrow(_cursor, "localName");
          final int _cursorIndexOfCustomName = CursorUtil.getColumnIndexOrThrow(_cursor, "customName");
          final int _cursorIndexOfImportAdvSetId = CursorUtil.getColumnIndexOrThrow(_cursor, "importAdvSetId");
          final int _cursorIndexOfImportCompanyId = CursorUtil.getColumnIndexOrThrow(_cursor, "importCompanyId");
          final int _cursorIndexOfImportRemainingPrefixHex = CursorUtil.getColumnIndexOrThrow(_cursor, "importRemainingPrefixHex");
          final int _cursorIndexOfImportExpectedMinLen = CursorUtil.getColumnIndexOrThrow(_cursor, "importExpectedMinLen");
          final int _cursorIndexOfCompanyIdFilterEnabled = CursorUtil.getColumnIndexOrThrow(_cursor, "companyIdFilterEnabled");
          final int _cursorIndexOfCompanyIdValue = CursorUtil.getColumnIndexOrThrow(_cursor, "companyIdValue");
          final int _cursorIndexOfLocalNameFilterEnabled = CursorUtil.getColumnIndexOrThrow(_cursor, "localNameFilterEnabled");
          final int _cursorIndexOfLocalNameValue = CursorUtil.getColumnIndexOrThrow(_cursor, "localNameValue");
          final int _cursorIndexOfTempDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataOffset");
          final int _cursorIndexOfTempDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataLength");
          final int _cursorIndexOfTempSlope = CursorUtil.getColumnIndexOrThrow(_cursor, "tempSlope");
          final int _cursorIndexOfTempOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "tempOffset");
          final int _cursorIndexOfVccDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataOffset");
          final int _cursorIndexOfVccDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataLength");
          final int _cursorIndexOfVccScale = CursorUtil.getColumnIndexOrThrow(_cursor, "vccScale");
          final int _cursorIndexOfGpioDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataOffset");
          final int _cursorIndexOfGpioDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataLength");
          final int _cursorIndexOfTemperatureLittleEndian = CursorUtil.getColumnIndexOrThrow(_cursor, "temperatureLittleEndian");
          final int _cursorIndexOfLowThresholdC = CursorUtil.getColumnIndexOrThrow(_cursor, "lowThresholdC");
          final int _cursorIndexOfHighThresholdC = CursorUtil.getColumnIndexOrThrow(_cursor, "highThresholdC");
          final int _cursorIndexOfUnitPreference = CursorUtil.getColumnIndexOrThrow(_cursor, "unitPreference");
          final List<DeviceProfileEntity> _result = new ArrayList<DeviceProfileEntity>(_cursor.getCount());
          while (_cursor.moveToNext()) {
            final DeviceProfileEntity _item;
            final String _tmpDeviceKey;
            _tmpDeviceKey = _cursor.getString(_cursorIndexOfDeviceKey);
            final String _tmpLocalName;
            _tmpLocalName = _cursor.getString(_cursorIndexOfLocalName);
            final String _tmpCustomName;
            _tmpCustomName = _cursor.getString(_cursorIndexOfCustomName);
            final Integer _tmpImportAdvSetId;
            if (_cursor.isNull(_cursorIndexOfImportAdvSetId)) {
              _tmpImportAdvSetId = null;
            } else {
              _tmpImportAdvSetId = _cursor.getInt(_cursorIndexOfImportAdvSetId);
            }
            final Integer _tmpImportCompanyId;
            if (_cursor.isNull(_cursorIndexOfImportCompanyId)) {
              _tmpImportCompanyId = null;
            } else {
              _tmpImportCompanyId = _cursor.getInt(_cursorIndexOfImportCompanyId);
            }
            final String _tmpImportRemainingPrefixHex;
            if (_cursor.isNull(_cursorIndexOfImportRemainingPrefixHex)) {
              _tmpImportRemainingPrefixHex = null;
            } else {
              _tmpImportRemainingPrefixHex = _cursor.getString(_cursorIndexOfImportRemainingPrefixHex);
            }
            final Integer _tmpImportExpectedMinLen;
            if (_cursor.isNull(_cursorIndexOfImportExpectedMinLen)) {
              _tmpImportExpectedMinLen = null;
            } else {
              _tmpImportExpectedMinLen = _cursor.getInt(_cursorIndexOfImportExpectedMinLen);
            }
            final boolean _tmpCompanyIdFilterEnabled;
            final int _tmp;
            _tmp = _cursor.getInt(_cursorIndexOfCompanyIdFilterEnabled);
            _tmpCompanyIdFilterEnabled = _tmp != 0;
            final int _tmpCompanyIdValue;
            _tmpCompanyIdValue = _cursor.getInt(_cursorIndexOfCompanyIdValue);
            final boolean _tmpLocalNameFilterEnabled;
            final int _tmp_1;
            _tmp_1 = _cursor.getInt(_cursorIndexOfLocalNameFilterEnabled);
            _tmpLocalNameFilterEnabled = _tmp_1 != 0;
            final String _tmpLocalNameValue;
            _tmpLocalNameValue = _cursor.getString(_cursorIndexOfLocalNameValue);
            final int _tmpTempDataOffset;
            _tmpTempDataOffset = _cursor.getInt(_cursorIndexOfTempDataOffset);
            final int _tmpTempDataLength;
            _tmpTempDataLength = _cursor.getInt(_cursorIndexOfTempDataLength);
            final float _tmpTempSlope;
            _tmpTempSlope = _cursor.getFloat(_cursorIndexOfTempSlope);
            final float _tmpTempOffset;
            _tmpTempOffset = _cursor.getFloat(_cursorIndexOfTempOffset);
            final int _tmpVccDataOffset;
            _tmpVccDataOffset = _cursor.getInt(_cursorIndexOfVccDataOffset);
            final int _tmpVccDataLength;
            _tmpVccDataLength = _cursor.getInt(_cursorIndexOfVccDataLength);
            final Float _tmpVccScale;
            if (_cursor.isNull(_cursorIndexOfVccScale)) {
              _tmpVccScale = null;
            } else {
              _tmpVccScale = _cursor.getFloat(_cursorIndexOfVccScale);
            }
            final int _tmpGpioDataOffset;
            _tmpGpioDataOffset = _cursor.getInt(_cursorIndexOfGpioDataOffset);
            final int _tmpGpioDataLength;
            _tmpGpioDataLength = _cursor.getInt(_cursorIndexOfGpioDataLength);
            final boolean _tmpTemperatureLittleEndian;
            final int _tmp_2;
            _tmp_2 = _cursor.getInt(_cursorIndexOfTemperatureLittleEndian);
            _tmpTemperatureLittleEndian = _tmp_2 != 0;
            final float _tmpLowThresholdC;
            _tmpLowThresholdC = _cursor.getFloat(_cursorIndexOfLowThresholdC);
            final float _tmpHighThresholdC;
            _tmpHighThresholdC = _cursor.getFloat(_cursorIndexOfHighThresholdC);
            final String _tmpUnitPreference;
            _tmpUnitPreference = _cursor.getString(_cursorIndexOfUnitPreference);
            _item = new DeviceProfileEntity(_tmpDeviceKey,_tmpLocalName,_tmpCustomName,_tmpImportAdvSetId,_tmpImportCompanyId,_tmpImportRemainingPrefixHex,_tmpImportExpectedMinLen,_tmpCompanyIdFilterEnabled,_tmpCompanyIdValue,_tmpLocalNameFilterEnabled,_tmpLocalNameValue,_tmpTempDataOffset,_tmpTempDataLength,_tmpTempSlope,_tmpTempOffset,_tmpVccDataOffset,_tmpVccDataLength,_tmpVccScale,_tmpGpioDataOffset,_tmpGpioDataLength,_tmpTemperatureLittleEndian,_tmpLowThresholdC,_tmpHighThresholdC,_tmpUnitPreference);
            _result.add(_item);
          }
          return _result;
        } finally {
          _cursor.close();
        }
      }

      @Override
      protected void finalize() {
        _statement.release();
      }
    });
  }

  @Override
  public Object getByKey(final String deviceKey,
      final Continuation<? super DeviceProfileEntity> $completion) {
    final String _sql = "SELECT * FROM device_profiles WHERE deviceKey = ? LIMIT 1";
    final RoomSQLiteQuery _statement = RoomSQLiteQuery.acquire(_sql, 1);
    int _argIndex = 1;
    _statement.bindString(_argIndex, deviceKey);
    final CancellationSignal _cancellationSignal = DBUtil.createCancellationSignal();
    return CoroutinesRoom.execute(__db, false, _cancellationSignal, new Callable<DeviceProfileEntity>() {
      @Override
      @Nullable
      public DeviceProfileEntity call() throws Exception {
        final Cursor _cursor = DBUtil.query(__db, _statement, false, null);
        try {
          final int _cursorIndexOfDeviceKey = CursorUtil.getColumnIndexOrThrow(_cursor, "deviceKey");
          final int _cursorIndexOfLocalName = CursorUtil.getColumnIndexOrThrow(_cursor, "localName");
          final int _cursorIndexOfCustomName = CursorUtil.getColumnIndexOrThrow(_cursor, "customName");
          final int _cursorIndexOfImportAdvSetId = CursorUtil.getColumnIndexOrThrow(_cursor, "importAdvSetId");
          final int _cursorIndexOfImportCompanyId = CursorUtil.getColumnIndexOrThrow(_cursor, "importCompanyId");
          final int _cursorIndexOfImportRemainingPrefixHex = CursorUtil.getColumnIndexOrThrow(_cursor, "importRemainingPrefixHex");
          final int _cursorIndexOfImportExpectedMinLen = CursorUtil.getColumnIndexOrThrow(_cursor, "importExpectedMinLen");
          final int _cursorIndexOfCompanyIdFilterEnabled = CursorUtil.getColumnIndexOrThrow(_cursor, "companyIdFilterEnabled");
          final int _cursorIndexOfCompanyIdValue = CursorUtil.getColumnIndexOrThrow(_cursor, "companyIdValue");
          final int _cursorIndexOfLocalNameFilterEnabled = CursorUtil.getColumnIndexOrThrow(_cursor, "localNameFilterEnabled");
          final int _cursorIndexOfLocalNameValue = CursorUtil.getColumnIndexOrThrow(_cursor, "localNameValue");
          final int _cursorIndexOfTempDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataOffset");
          final int _cursorIndexOfTempDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataLength");
          final int _cursorIndexOfTempSlope = CursorUtil.getColumnIndexOrThrow(_cursor, "tempSlope");
          final int _cursorIndexOfTempOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "tempOffset");
          final int _cursorIndexOfVccDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataOffset");
          final int _cursorIndexOfVccDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataLength");
          final int _cursorIndexOfVccScale = CursorUtil.getColumnIndexOrThrow(_cursor, "vccScale");
          final int _cursorIndexOfGpioDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataOffset");
          final int _cursorIndexOfGpioDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataLength");
          final int _cursorIndexOfTemperatureLittleEndian = CursorUtil.getColumnIndexOrThrow(_cursor, "temperatureLittleEndian");
          final int _cursorIndexOfLowThresholdC = CursorUtil.getColumnIndexOrThrow(_cursor, "lowThresholdC");
          final int _cursorIndexOfHighThresholdC = CursorUtil.getColumnIndexOrThrow(_cursor, "highThresholdC");
          final int _cursorIndexOfUnitPreference = CursorUtil.getColumnIndexOrThrow(_cursor, "unitPreference");
          final DeviceProfileEntity _result;
          if (_cursor.moveToFirst()) {
            final String _tmpDeviceKey;
            _tmpDeviceKey = _cursor.getString(_cursorIndexOfDeviceKey);
            final String _tmpLocalName;
            _tmpLocalName = _cursor.getString(_cursorIndexOfLocalName);
            final String _tmpCustomName;
            _tmpCustomName = _cursor.getString(_cursorIndexOfCustomName);
            final Integer _tmpImportAdvSetId;
            if (_cursor.isNull(_cursorIndexOfImportAdvSetId)) {
              _tmpImportAdvSetId = null;
            } else {
              _tmpImportAdvSetId = _cursor.getInt(_cursorIndexOfImportAdvSetId);
            }
            final Integer _tmpImportCompanyId;
            if (_cursor.isNull(_cursorIndexOfImportCompanyId)) {
              _tmpImportCompanyId = null;
            } else {
              _tmpImportCompanyId = _cursor.getInt(_cursorIndexOfImportCompanyId);
            }
            final String _tmpImportRemainingPrefixHex;
            if (_cursor.isNull(_cursorIndexOfImportRemainingPrefixHex)) {
              _tmpImportRemainingPrefixHex = null;
            } else {
              _tmpImportRemainingPrefixHex = _cursor.getString(_cursorIndexOfImportRemainingPrefixHex);
            }
            final Integer _tmpImportExpectedMinLen;
            if (_cursor.isNull(_cursorIndexOfImportExpectedMinLen)) {
              _tmpImportExpectedMinLen = null;
            } else {
              _tmpImportExpectedMinLen = _cursor.getInt(_cursorIndexOfImportExpectedMinLen);
            }
            final boolean _tmpCompanyIdFilterEnabled;
            final int _tmp;
            _tmp = _cursor.getInt(_cursorIndexOfCompanyIdFilterEnabled);
            _tmpCompanyIdFilterEnabled = _tmp != 0;
            final int _tmpCompanyIdValue;
            _tmpCompanyIdValue = _cursor.getInt(_cursorIndexOfCompanyIdValue);
            final boolean _tmpLocalNameFilterEnabled;
            final int _tmp_1;
            _tmp_1 = _cursor.getInt(_cursorIndexOfLocalNameFilterEnabled);
            _tmpLocalNameFilterEnabled = _tmp_1 != 0;
            final String _tmpLocalNameValue;
            _tmpLocalNameValue = _cursor.getString(_cursorIndexOfLocalNameValue);
            final int _tmpTempDataOffset;
            _tmpTempDataOffset = _cursor.getInt(_cursorIndexOfTempDataOffset);
            final int _tmpTempDataLength;
            _tmpTempDataLength = _cursor.getInt(_cursorIndexOfTempDataLength);
            final float _tmpTempSlope;
            _tmpTempSlope = _cursor.getFloat(_cursorIndexOfTempSlope);
            final float _tmpTempOffset;
            _tmpTempOffset = _cursor.getFloat(_cursorIndexOfTempOffset);
            final int _tmpVccDataOffset;
            _tmpVccDataOffset = _cursor.getInt(_cursorIndexOfVccDataOffset);
            final int _tmpVccDataLength;
            _tmpVccDataLength = _cursor.getInt(_cursorIndexOfVccDataLength);
            final Float _tmpVccScale;
            if (_cursor.isNull(_cursorIndexOfVccScale)) {
              _tmpVccScale = null;
            } else {
              _tmpVccScale = _cursor.getFloat(_cursorIndexOfVccScale);
            }
            final int _tmpGpioDataOffset;
            _tmpGpioDataOffset = _cursor.getInt(_cursorIndexOfGpioDataOffset);
            final int _tmpGpioDataLength;
            _tmpGpioDataLength = _cursor.getInt(_cursorIndexOfGpioDataLength);
            final boolean _tmpTemperatureLittleEndian;
            final int _tmp_2;
            _tmp_2 = _cursor.getInt(_cursorIndexOfTemperatureLittleEndian);
            _tmpTemperatureLittleEndian = _tmp_2 != 0;
            final float _tmpLowThresholdC;
            _tmpLowThresholdC = _cursor.getFloat(_cursorIndexOfLowThresholdC);
            final float _tmpHighThresholdC;
            _tmpHighThresholdC = _cursor.getFloat(_cursorIndexOfHighThresholdC);
            final String _tmpUnitPreference;
            _tmpUnitPreference = _cursor.getString(_cursorIndexOfUnitPreference);
            _result = new DeviceProfileEntity(_tmpDeviceKey,_tmpLocalName,_tmpCustomName,_tmpImportAdvSetId,_tmpImportCompanyId,_tmpImportRemainingPrefixHex,_tmpImportExpectedMinLen,_tmpCompanyIdFilterEnabled,_tmpCompanyIdValue,_tmpLocalNameFilterEnabled,_tmpLocalNameValue,_tmpTempDataOffset,_tmpTempDataLength,_tmpTempSlope,_tmpTempOffset,_tmpVccDataOffset,_tmpVccDataLength,_tmpVccScale,_tmpGpioDataOffset,_tmpGpioDataLength,_tmpTemperatureLittleEndian,_tmpLowThresholdC,_tmpHighThresholdC,_tmpUnitPreference);
          } else {
            _result = null;
          }
          return _result;
        } finally {
          _cursor.close();
          _statement.release();
        }
      }
    }, $completion);
  }

  @NonNull
  public static List<Class<?>> getRequiredConverters() {
    return Collections.emptyList();
  }
}

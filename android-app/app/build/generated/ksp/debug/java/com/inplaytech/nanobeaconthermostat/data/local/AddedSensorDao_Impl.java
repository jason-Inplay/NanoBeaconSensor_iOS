package com.inplaytech.nanobeaconthermostat.data.local;

import android.database.Cursor;
import android.os.CancellationSignal;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.room.CoroutinesRoom;
import androidx.room.EntityInsertionAdapter;
import androidx.room.RoomDatabase;
import androidx.room.RoomSQLiteQuery;
import androidx.room.SharedSQLiteStatement;
import androidx.room.util.CursorUtil;
import androidx.room.util.DBUtil;
import androidx.sqlite.db.SupportSQLiteStatement;
import java.lang.Boolean;
import java.lang.Class;
import java.lang.Exception;
import java.lang.Float;
import java.lang.Integer;
import java.lang.Long;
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
public final class AddedSensorDao_Impl implements AddedSensorDao {
  private final RoomDatabase __db;

  private final EntityInsertionAdapter<AddedSensorEntity> __insertionAdapterOfAddedSensorEntity;

  private final SharedSQLiteStatement __preparedStmtOfDelete;

  public AddedSensorDao_Impl(@NonNull final RoomDatabase __db) {
    this.__db = __db;
    this.__insertionAdapterOfAddedSensorEntity = new EntityInsertionAdapter<AddedSensorEntity>(__db) {
      @Override
      @NonNull
      protected String createQuery() {
        return "INSERT OR REPLACE INTO `added_sensors` (`deviceKey`,`macAddress`,`localName`,`customName`,`expectedLocalName`,`displayName`,`configFileName`,`expectedBdAddress`,`isBDProvisioned`,`bdMatchEndianness`,`tempDataOffset`,`tempDataLength`,`vccDataOffset`,`vccDataLength`,`vccScale`,`gpioDataOffset`,`gpioDataLength`,`createdAtEpochMs`,`lastTemperatureC`,`lastVccVoltage`,`lastGpioValue`,`lastSeenEpochMs`) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)";
      }

      @Override
      protected void bind(@NonNull final SupportSQLiteStatement statement,
          @NonNull final AddedSensorEntity entity) {
        statement.bindString(1, entity.getDeviceKey());
        if (entity.getMacAddress() == null) {
          statement.bindNull(2);
        } else {
          statement.bindString(2, entity.getMacAddress());
        }
        statement.bindString(3, entity.getLocalName());
        statement.bindString(4, entity.getCustomName());
        if (entity.getExpectedLocalName() == null) {
          statement.bindNull(5);
        } else {
          statement.bindString(5, entity.getExpectedLocalName());
        }
        if (entity.getDisplayName() == null) {
          statement.bindNull(6);
        } else {
          statement.bindString(6, entity.getDisplayName());
        }
        if (entity.getConfigFileName() == null) {
          statement.bindNull(7);
        } else {
          statement.bindString(7, entity.getConfigFileName());
        }
        if (entity.getExpectedBdAddress() == null) {
          statement.bindNull(8);
        } else {
          statement.bindString(8, entity.getExpectedBdAddress());
        }
        final int _tmp = entity.isBDProvisioned() ? 1 : 0;
        statement.bindLong(9, _tmp);
        if (entity.getBdMatchEndianness() == null) {
          statement.bindNull(10);
        } else {
          statement.bindString(10, entity.getBdMatchEndianness());
        }
        if (entity.getTempDataOffset() == null) {
          statement.bindNull(11);
        } else {
          statement.bindLong(11, entity.getTempDataOffset());
        }
        if (entity.getTempDataLength() == null) {
          statement.bindNull(12);
        } else {
          statement.bindLong(12, entity.getTempDataLength());
        }
        if (entity.getVccDataOffset() == null) {
          statement.bindNull(13);
        } else {
          statement.bindLong(13, entity.getVccDataOffset());
        }
        if (entity.getVccDataLength() == null) {
          statement.bindNull(14);
        } else {
          statement.bindLong(14, entity.getVccDataLength());
        }
        if (entity.getVccScale() == null) {
          statement.bindNull(15);
        } else {
          statement.bindDouble(15, entity.getVccScale());
        }
        if (entity.getGpioDataOffset() == null) {
          statement.bindNull(16);
        } else {
          statement.bindLong(16, entity.getGpioDataOffset());
        }
        if (entity.getGpioDataLength() == null) {
          statement.bindNull(17);
        } else {
          statement.bindLong(17, entity.getGpioDataLength());
        }
        statement.bindLong(18, entity.getCreatedAtEpochMs());
        if (entity.getLastTemperatureC() == null) {
          statement.bindNull(19);
        } else {
          statement.bindDouble(19, entity.getLastTemperatureC());
        }
        if (entity.getLastVccVoltage() == null) {
          statement.bindNull(20);
        } else {
          statement.bindDouble(20, entity.getLastVccVoltage());
        }
        if (entity.getLastGpioValue() == null) {
          statement.bindNull(21);
        } else {
          statement.bindLong(21, entity.getLastGpioValue());
        }
        if (entity.getLastSeenEpochMs() == null) {
          statement.bindNull(22);
        } else {
          statement.bindLong(22, entity.getLastSeenEpochMs());
        }
      }
    };
    this.__preparedStmtOfDelete = new SharedSQLiteStatement(__db) {
      @Override
      @NonNull
      public String createQuery() {
        final String _query = "DELETE FROM added_sensors WHERE deviceKey = ?";
        return _query;
      }
    };
  }

  @Override
  public Object upsert(final AddedSensorEntity sensor,
      final Continuation<? super Unit> $completion) {
    return CoroutinesRoom.execute(__db, true, new Callable<Unit>() {
      @Override
      @NonNull
      public Unit call() throws Exception {
        __db.beginTransaction();
        try {
          __insertionAdapterOfAddedSensorEntity.insert(sensor);
          __db.setTransactionSuccessful();
          return Unit.INSTANCE;
        } finally {
          __db.endTransaction();
        }
      }
    }, $completion);
  }

  @Override
  public Object delete(final String deviceKey, final Continuation<? super Unit> $completion) {
    return CoroutinesRoom.execute(__db, true, new Callable<Unit>() {
      @Override
      @NonNull
      public Unit call() throws Exception {
        final SupportSQLiteStatement _stmt = __preparedStmtOfDelete.acquire();
        int _argIndex = 1;
        _stmt.bindString(_argIndex, deviceKey);
        try {
          __db.beginTransaction();
          try {
            _stmt.executeUpdateDelete();
            __db.setTransactionSuccessful();
            return Unit.INSTANCE;
          } finally {
            __db.endTransaction();
          }
        } finally {
          __preparedStmtOfDelete.release(_stmt);
        }
      }
    }, $completion);
  }

  @Override
  public Flow<List<AddedSensorEntity>> observeAll() {
    final String _sql = "SELECT * FROM added_sensors";
    final RoomSQLiteQuery _statement = RoomSQLiteQuery.acquire(_sql, 0);
    return CoroutinesRoom.createFlow(__db, false, new String[] {"added_sensors"}, new Callable<List<AddedSensorEntity>>() {
      @Override
      @NonNull
      public List<AddedSensorEntity> call() throws Exception {
        final Cursor _cursor = DBUtil.query(__db, _statement, false, null);
        try {
          final int _cursorIndexOfDeviceKey = CursorUtil.getColumnIndexOrThrow(_cursor, "deviceKey");
          final int _cursorIndexOfMacAddress = CursorUtil.getColumnIndexOrThrow(_cursor, "macAddress");
          final int _cursorIndexOfLocalName = CursorUtil.getColumnIndexOrThrow(_cursor, "localName");
          final int _cursorIndexOfCustomName = CursorUtil.getColumnIndexOrThrow(_cursor, "customName");
          final int _cursorIndexOfExpectedLocalName = CursorUtil.getColumnIndexOrThrow(_cursor, "expectedLocalName");
          final int _cursorIndexOfDisplayName = CursorUtil.getColumnIndexOrThrow(_cursor, "displayName");
          final int _cursorIndexOfConfigFileName = CursorUtil.getColumnIndexOrThrow(_cursor, "configFileName");
          final int _cursorIndexOfExpectedBdAddress = CursorUtil.getColumnIndexOrThrow(_cursor, "expectedBdAddress");
          final int _cursorIndexOfIsBDProvisioned = CursorUtil.getColumnIndexOrThrow(_cursor, "isBDProvisioned");
          final int _cursorIndexOfBdMatchEndianness = CursorUtil.getColumnIndexOrThrow(_cursor, "bdMatchEndianness");
          final int _cursorIndexOfTempDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataOffset");
          final int _cursorIndexOfTempDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataLength");
          final int _cursorIndexOfVccDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataOffset");
          final int _cursorIndexOfVccDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataLength");
          final int _cursorIndexOfVccScale = CursorUtil.getColumnIndexOrThrow(_cursor, "vccScale");
          final int _cursorIndexOfGpioDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataOffset");
          final int _cursorIndexOfGpioDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataLength");
          final int _cursorIndexOfCreatedAtEpochMs = CursorUtil.getColumnIndexOrThrow(_cursor, "createdAtEpochMs");
          final int _cursorIndexOfLastTemperatureC = CursorUtil.getColumnIndexOrThrow(_cursor, "lastTemperatureC");
          final int _cursorIndexOfLastVccVoltage = CursorUtil.getColumnIndexOrThrow(_cursor, "lastVccVoltage");
          final int _cursorIndexOfLastGpioValue = CursorUtil.getColumnIndexOrThrow(_cursor, "lastGpioValue");
          final int _cursorIndexOfLastSeenEpochMs = CursorUtil.getColumnIndexOrThrow(_cursor, "lastSeenEpochMs");
          final List<AddedSensorEntity> _result = new ArrayList<AddedSensorEntity>(_cursor.getCount());
          while (_cursor.moveToNext()) {
            final AddedSensorEntity _item;
            final String _tmpDeviceKey;
            _tmpDeviceKey = _cursor.getString(_cursorIndexOfDeviceKey);
            final String _tmpMacAddress;
            if (_cursor.isNull(_cursorIndexOfMacAddress)) {
              _tmpMacAddress = null;
            } else {
              _tmpMacAddress = _cursor.getString(_cursorIndexOfMacAddress);
            }
            final String _tmpLocalName;
            _tmpLocalName = _cursor.getString(_cursorIndexOfLocalName);
            final String _tmpCustomName;
            _tmpCustomName = _cursor.getString(_cursorIndexOfCustomName);
            final String _tmpExpectedLocalName;
            if (_cursor.isNull(_cursorIndexOfExpectedLocalName)) {
              _tmpExpectedLocalName = null;
            } else {
              _tmpExpectedLocalName = _cursor.getString(_cursorIndexOfExpectedLocalName);
            }
            final String _tmpDisplayName;
            if (_cursor.isNull(_cursorIndexOfDisplayName)) {
              _tmpDisplayName = null;
            } else {
              _tmpDisplayName = _cursor.getString(_cursorIndexOfDisplayName);
            }
            final String _tmpConfigFileName;
            if (_cursor.isNull(_cursorIndexOfConfigFileName)) {
              _tmpConfigFileName = null;
            } else {
              _tmpConfigFileName = _cursor.getString(_cursorIndexOfConfigFileName);
            }
            final String _tmpExpectedBdAddress;
            if (_cursor.isNull(_cursorIndexOfExpectedBdAddress)) {
              _tmpExpectedBdAddress = null;
            } else {
              _tmpExpectedBdAddress = _cursor.getString(_cursorIndexOfExpectedBdAddress);
            }
            final boolean _tmpIsBDProvisioned;
            final int _tmp;
            _tmp = _cursor.getInt(_cursorIndexOfIsBDProvisioned);
            _tmpIsBDProvisioned = _tmp != 0;
            final String _tmpBdMatchEndianness;
            if (_cursor.isNull(_cursorIndexOfBdMatchEndianness)) {
              _tmpBdMatchEndianness = null;
            } else {
              _tmpBdMatchEndianness = _cursor.getString(_cursorIndexOfBdMatchEndianness);
            }
            final Integer _tmpTempDataOffset;
            if (_cursor.isNull(_cursorIndexOfTempDataOffset)) {
              _tmpTempDataOffset = null;
            } else {
              _tmpTempDataOffset = _cursor.getInt(_cursorIndexOfTempDataOffset);
            }
            final Integer _tmpTempDataLength;
            if (_cursor.isNull(_cursorIndexOfTempDataLength)) {
              _tmpTempDataLength = null;
            } else {
              _tmpTempDataLength = _cursor.getInt(_cursorIndexOfTempDataLength);
            }
            final Integer _tmpVccDataOffset;
            if (_cursor.isNull(_cursorIndexOfVccDataOffset)) {
              _tmpVccDataOffset = null;
            } else {
              _tmpVccDataOffset = _cursor.getInt(_cursorIndexOfVccDataOffset);
            }
            final Integer _tmpVccDataLength;
            if (_cursor.isNull(_cursorIndexOfVccDataLength)) {
              _tmpVccDataLength = null;
            } else {
              _tmpVccDataLength = _cursor.getInt(_cursorIndexOfVccDataLength);
            }
            final Float _tmpVccScale;
            if (_cursor.isNull(_cursorIndexOfVccScale)) {
              _tmpVccScale = null;
            } else {
              _tmpVccScale = _cursor.getFloat(_cursorIndexOfVccScale);
            }
            final Integer _tmpGpioDataOffset;
            if (_cursor.isNull(_cursorIndexOfGpioDataOffset)) {
              _tmpGpioDataOffset = null;
            } else {
              _tmpGpioDataOffset = _cursor.getInt(_cursorIndexOfGpioDataOffset);
            }
            final Integer _tmpGpioDataLength;
            if (_cursor.isNull(_cursorIndexOfGpioDataLength)) {
              _tmpGpioDataLength = null;
            } else {
              _tmpGpioDataLength = _cursor.getInt(_cursorIndexOfGpioDataLength);
            }
            final long _tmpCreatedAtEpochMs;
            _tmpCreatedAtEpochMs = _cursor.getLong(_cursorIndexOfCreatedAtEpochMs);
            final Float _tmpLastTemperatureC;
            if (_cursor.isNull(_cursorIndexOfLastTemperatureC)) {
              _tmpLastTemperatureC = null;
            } else {
              _tmpLastTemperatureC = _cursor.getFloat(_cursorIndexOfLastTemperatureC);
            }
            final Float _tmpLastVccVoltage;
            if (_cursor.isNull(_cursorIndexOfLastVccVoltage)) {
              _tmpLastVccVoltage = null;
            } else {
              _tmpLastVccVoltage = _cursor.getFloat(_cursorIndexOfLastVccVoltage);
            }
            final Integer _tmpLastGpioValue;
            if (_cursor.isNull(_cursorIndexOfLastGpioValue)) {
              _tmpLastGpioValue = null;
            } else {
              _tmpLastGpioValue = _cursor.getInt(_cursorIndexOfLastGpioValue);
            }
            final Long _tmpLastSeenEpochMs;
            if (_cursor.isNull(_cursorIndexOfLastSeenEpochMs)) {
              _tmpLastSeenEpochMs = null;
            } else {
              _tmpLastSeenEpochMs = _cursor.getLong(_cursorIndexOfLastSeenEpochMs);
            }
            _item = new AddedSensorEntity(_tmpDeviceKey,_tmpMacAddress,_tmpLocalName,_tmpCustomName,_tmpExpectedLocalName,_tmpDisplayName,_tmpConfigFileName,_tmpExpectedBdAddress,_tmpIsBDProvisioned,_tmpBdMatchEndianness,_tmpTempDataOffset,_tmpTempDataLength,_tmpVccDataOffset,_tmpVccDataLength,_tmpVccScale,_tmpGpioDataOffset,_tmpGpioDataLength,_tmpCreatedAtEpochMs,_tmpLastTemperatureC,_tmpLastVccVoltage,_tmpLastGpioValue,_tmpLastSeenEpochMs);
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
  public Object isAdded(final String deviceKey, final Continuation<? super Boolean> $completion) {
    final String _sql = "SELECT EXISTS(SELECT 1 FROM added_sensors WHERE deviceKey = ?)";
    final RoomSQLiteQuery _statement = RoomSQLiteQuery.acquire(_sql, 1);
    int _argIndex = 1;
    _statement.bindString(_argIndex, deviceKey);
    final CancellationSignal _cancellationSignal = DBUtil.createCancellationSignal();
    return CoroutinesRoom.execute(__db, false, _cancellationSignal, new Callable<Boolean>() {
      @Override
      @NonNull
      public Boolean call() throws Exception {
        final Cursor _cursor = DBUtil.query(__db, _statement, false, null);
        try {
          final Boolean _result;
          if (_cursor.moveToFirst()) {
            final int _tmp;
            _tmp = _cursor.getInt(0);
            _result = _tmp != 0;
          } else {
            _result = false;
          }
          return _result;
        } finally {
          _cursor.close();
          _statement.release();
        }
      }
    }, $completion);
  }

  @Override
  public Object getByKey(final String deviceKey,
      final Continuation<? super AddedSensorEntity> $completion) {
    final String _sql = "SELECT * FROM added_sensors WHERE deviceKey = ? LIMIT 1";
    final RoomSQLiteQuery _statement = RoomSQLiteQuery.acquire(_sql, 1);
    int _argIndex = 1;
    _statement.bindString(_argIndex, deviceKey);
    final CancellationSignal _cancellationSignal = DBUtil.createCancellationSignal();
    return CoroutinesRoom.execute(__db, false, _cancellationSignal, new Callable<AddedSensorEntity>() {
      @Override
      @Nullable
      public AddedSensorEntity call() throws Exception {
        final Cursor _cursor = DBUtil.query(__db, _statement, false, null);
        try {
          final int _cursorIndexOfDeviceKey = CursorUtil.getColumnIndexOrThrow(_cursor, "deviceKey");
          final int _cursorIndexOfMacAddress = CursorUtil.getColumnIndexOrThrow(_cursor, "macAddress");
          final int _cursorIndexOfLocalName = CursorUtil.getColumnIndexOrThrow(_cursor, "localName");
          final int _cursorIndexOfCustomName = CursorUtil.getColumnIndexOrThrow(_cursor, "customName");
          final int _cursorIndexOfExpectedLocalName = CursorUtil.getColumnIndexOrThrow(_cursor, "expectedLocalName");
          final int _cursorIndexOfDisplayName = CursorUtil.getColumnIndexOrThrow(_cursor, "displayName");
          final int _cursorIndexOfConfigFileName = CursorUtil.getColumnIndexOrThrow(_cursor, "configFileName");
          final int _cursorIndexOfExpectedBdAddress = CursorUtil.getColumnIndexOrThrow(_cursor, "expectedBdAddress");
          final int _cursorIndexOfIsBDProvisioned = CursorUtil.getColumnIndexOrThrow(_cursor, "isBDProvisioned");
          final int _cursorIndexOfBdMatchEndianness = CursorUtil.getColumnIndexOrThrow(_cursor, "bdMatchEndianness");
          final int _cursorIndexOfTempDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataOffset");
          final int _cursorIndexOfTempDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "tempDataLength");
          final int _cursorIndexOfVccDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataOffset");
          final int _cursorIndexOfVccDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "vccDataLength");
          final int _cursorIndexOfVccScale = CursorUtil.getColumnIndexOrThrow(_cursor, "vccScale");
          final int _cursorIndexOfGpioDataOffset = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataOffset");
          final int _cursorIndexOfGpioDataLength = CursorUtil.getColumnIndexOrThrow(_cursor, "gpioDataLength");
          final int _cursorIndexOfCreatedAtEpochMs = CursorUtil.getColumnIndexOrThrow(_cursor, "createdAtEpochMs");
          final int _cursorIndexOfLastTemperatureC = CursorUtil.getColumnIndexOrThrow(_cursor, "lastTemperatureC");
          final int _cursorIndexOfLastVccVoltage = CursorUtil.getColumnIndexOrThrow(_cursor, "lastVccVoltage");
          final int _cursorIndexOfLastGpioValue = CursorUtil.getColumnIndexOrThrow(_cursor, "lastGpioValue");
          final int _cursorIndexOfLastSeenEpochMs = CursorUtil.getColumnIndexOrThrow(_cursor, "lastSeenEpochMs");
          final AddedSensorEntity _result;
          if (_cursor.moveToFirst()) {
            final String _tmpDeviceKey;
            _tmpDeviceKey = _cursor.getString(_cursorIndexOfDeviceKey);
            final String _tmpMacAddress;
            if (_cursor.isNull(_cursorIndexOfMacAddress)) {
              _tmpMacAddress = null;
            } else {
              _tmpMacAddress = _cursor.getString(_cursorIndexOfMacAddress);
            }
            final String _tmpLocalName;
            _tmpLocalName = _cursor.getString(_cursorIndexOfLocalName);
            final String _tmpCustomName;
            _tmpCustomName = _cursor.getString(_cursorIndexOfCustomName);
            final String _tmpExpectedLocalName;
            if (_cursor.isNull(_cursorIndexOfExpectedLocalName)) {
              _tmpExpectedLocalName = null;
            } else {
              _tmpExpectedLocalName = _cursor.getString(_cursorIndexOfExpectedLocalName);
            }
            final String _tmpDisplayName;
            if (_cursor.isNull(_cursorIndexOfDisplayName)) {
              _tmpDisplayName = null;
            } else {
              _tmpDisplayName = _cursor.getString(_cursorIndexOfDisplayName);
            }
            final String _tmpConfigFileName;
            if (_cursor.isNull(_cursorIndexOfConfigFileName)) {
              _tmpConfigFileName = null;
            } else {
              _tmpConfigFileName = _cursor.getString(_cursorIndexOfConfigFileName);
            }
            final String _tmpExpectedBdAddress;
            if (_cursor.isNull(_cursorIndexOfExpectedBdAddress)) {
              _tmpExpectedBdAddress = null;
            } else {
              _tmpExpectedBdAddress = _cursor.getString(_cursorIndexOfExpectedBdAddress);
            }
            final boolean _tmpIsBDProvisioned;
            final int _tmp;
            _tmp = _cursor.getInt(_cursorIndexOfIsBDProvisioned);
            _tmpIsBDProvisioned = _tmp != 0;
            final String _tmpBdMatchEndianness;
            if (_cursor.isNull(_cursorIndexOfBdMatchEndianness)) {
              _tmpBdMatchEndianness = null;
            } else {
              _tmpBdMatchEndianness = _cursor.getString(_cursorIndexOfBdMatchEndianness);
            }
            final Integer _tmpTempDataOffset;
            if (_cursor.isNull(_cursorIndexOfTempDataOffset)) {
              _tmpTempDataOffset = null;
            } else {
              _tmpTempDataOffset = _cursor.getInt(_cursorIndexOfTempDataOffset);
            }
            final Integer _tmpTempDataLength;
            if (_cursor.isNull(_cursorIndexOfTempDataLength)) {
              _tmpTempDataLength = null;
            } else {
              _tmpTempDataLength = _cursor.getInt(_cursorIndexOfTempDataLength);
            }
            final Integer _tmpVccDataOffset;
            if (_cursor.isNull(_cursorIndexOfVccDataOffset)) {
              _tmpVccDataOffset = null;
            } else {
              _tmpVccDataOffset = _cursor.getInt(_cursorIndexOfVccDataOffset);
            }
            final Integer _tmpVccDataLength;
            if (_cursor.isNull(_cursorIndexOfVccDataLength)) {
              _tmpVccDataLength = null;
            } else {
              _tmpVccDataLength = _cursor.getInt(_cursorIndexOfVccDataLength);
            }
            final Float _tmpVccScale;
            if (_cursor.isNull(_cursorIndexOfVccScale)) {
              _tmpVccScale = null;
            } else {
              _tmpVccScale = _cursor.getFloat(_cursorIndexOfVccScale);
            }
            final Integer _tmpGpioDataOffset;
            if (_cursor.isNull(_cursorIndexOfGpioDataOffset)) {
              _tmpGpioDataOffset = null;
            } else {
              _tmpGpioDataOffset = _cursor.getInt(_cursorIndexOfGpioDataOffset);
            }
            final Integer _tmpGpioDataLength;
            if (_cursor.isNull(_cursorIndexOfGpioDataLength)) {
              _tmpGpioDataLength = null;
            } else {
              _tmpGpioDataLength = _cursor.getInt(_cursorIndexOfGpioDataLength);
            }
            final long _tmpCreatedAtEpochMs;
            _tmpCreatedAtEpochMs = _cursor.getLong(_cursorIndexOfCreatedAtEpochMs);
            final Float _tmpLastTemperatureC;
            if (_cursor.isNull(_cursorIndexOfLastTemperatureC)) {
              _tmpLastTemperatureC = null;
            } else {
              _tmpLastTemperatureC = _cursor.getFloat(_cursorIndexOfLastTemperatureC);
            }
            final Float _tmpLastVccVoltage;
            if (_cursor.isNull(_cursorIndexOfLastVccVoltage)) {
              _tmpLastVccVoltage = null;
            } else {
              _tmpLastVccVoltage = _cursor.getFloat(_cursorIndexOfLastVccVoltage);
            }
            final Integer _tmpLastGpioValue;
            if (_cursor.isNull(_cursorIndexOfLastGpioValue)) {
              _tmpLastGpioValue = null;
            } else {
              _tmpLastGpioValue = _cursor.getInt(_cursorIndexOfLastGpioValue);
            }
            final Long _tmpLastSeenEpochMs;
            if (_cursor.isNull(_cursorIndexOfLastSeenEpochMs)) {
              _tmpLastSeenEpochMs = null;
            } else {
              _tmpLastSeenEpochMs = _cursor.getLong(_cursorIndexOfLastSeenEpochMs);
            }
            _result = new AddedSensorEntity(_tmpDeviceKey,_tmpMacAddress,_tmpLocalName,_tmpCustomName,_tmpExpectedLocalName,_tmpDisplayName,_tmpConfigFileName,_tmpExpectedBdAddress,_tmpIsBDProvisioned,_tmpBdMatchEndianness,_tmpTempDataOffset,_tmpTempDataLength,_tmpVccDataOffset,_tmpVccDataLength,_tmpVccScale,_tmpGpioDataOffset,_tmpGpioDataLength,_tmpCreatedAtEpochMs,_tmpLastTemperatureC,_tmpLastVccVoltage,_tmpLastGpioValue,_tmpLastSeenEpochMs);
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

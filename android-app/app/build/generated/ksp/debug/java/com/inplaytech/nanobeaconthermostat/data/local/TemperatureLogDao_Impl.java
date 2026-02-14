package com.inplaytech.nanobeaconthermostat.data.local;

import android.database.Cursor;
import androidx.annotation.NonNull;
import androidx.room.CoroutinesRoom;
import androidx.room.EntityInsertionAdapter;
import androidx.room.RoomDatabase;
import androidx.room.RoomSQLiteQuery;
import androidx.room.SharedSQLiteStatement;
import androidx.room.util.CursorUtil;
import androidx.room.util.DBUtil;
import androidx.sqlite.db.SupportSQLiteStatement;
import java.lang.Class;
import java.lang.Exception;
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
public final class TemperatureLogDao_Impl implements TemperatureLogDao {
  private final RoomDatabase __db;

  private final EntityInsertionAdapter<TemperatureLogEntity> __insertionAdapterOfTemperatureLogEntity;

  private final SharedSQLiteStatement __preparedStmtOfPruneOlderThan;

  public TemperatureLogDao_Impl(@NonNull final RoomDatabase __db) {
    this.__db = __db;
    this.__insertionAdapterOfTemperatureLogEntity = new EntityInsertionAdapter<TemperatureLogEntity>(__db) {
      @Override
      @NonNull
      protected String createQuery() {
        return "INSERT OR REPLACE INTO `temperature_logs` (`id`,`deviceKey`,`timestampEpochMs`,`temperatureC`) VALUES (nullif(?, 0),?,?,?)";
      }

      @Override
      protected void bind(@NonNull final SupportSQLiteStatement statement,
          @NonNull final TemperatureLogEntity entity) {
        statement.bindLong(1, entity.getId());
        statement.bindString(2, entity.getDeviceKey());
        statement.bindLong(3, entity.getTimestampEpochMs());
        statement.bindDouble(4, entity.getTemperatureC());
      }
    };
    this.__preparedStmtOfPruneOlderThan = new SharedSQLiteStatement(__db) {
      @Override
      @NonNull
      public String createQuery() {
        final String _query = "DELETE FROM temperature_logs WHERE timestampEpochMs < ?";
        return _query;
      }
    };
  }

  @Override
  public Object insert(final TemperatureLogEntity entity,
      final Continuation<? super Unit> $completion) {
    return CoroutinesRoom.execute(__db, true, new Callable<Unit>() {
      @Override
      @NonNull
      public Unit call() throws Exception {
        __db.beginTransaction();
        try {
          __insertionAdapterOfTemperatureLogEntity.insert(entity);
          __db.setTransactionSuccessful();
          return Unit.INSTANCE;
        } finally {
          __db.endTransaction();
        }
      }
    }, $completion);
  }

  @Override
  public Object pruneOlderThan(final long beforeEpochMs,
      final Continuation<? super Unit> $completion) {
    return CoroutinesRoom.execute(__db, true, new Callable<Unit>() {
      @Override
      @NonNull
      public Unit call() throws Exception {
        final SupportSQLiteStatement _stmt = __preparedStmtOfPruneOlderThan.acquire();
        int _argIndex = 1;
        _stmt.bindLong(_argIndex, beforeEpochMs);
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
          __preparedStmtOfPruneOlderThan.release(_stmt);
        }
      }
    }, $completion);
  }

  @Override
  public Flow<List<TemperatureLogEntity>> observeHistory(final String deviceKey) {
    final String _sql = "SELECT * FROM temperature_logs WHERE deviceKey = ? ORDER BY timestampEpochMs ASC";
    final RoomSQLiteQuery _statement = RoomSQLiteQuery.acquire(_sql, 1);
    int _argIndex = 1;
    _statement.bindString(_argIndex, deviceKey);
    return CoroutinesRoom.createFlow(__db, false, new String[] {"temperature_logs"}, new Callable<List<TemperatureLogEntity>>() {
      @Override
      @NonNull
      public List<TemperatureLogEntity> call() throws Exception {
        final Cursor _cursor = DBUtil.query(__db, _statement, false, null);
        try {
          final int _cursorIndexOfId = CursorUtil.getColumnIndexOrThrow(_cursor, "id");
          final int _cursorIndexOfDeviceKey = CursorUtil.getColumnIndexOrThrow(_cursor, "deviceKey");
          final int _cursorIndexOfTimestampEpochMs = CursorUtil.getColumnIndexOrThrow(_cursor, "timestampEpochMs");
          final int _cursorIndexOfTemperatureC = CursorUtil.getColumnIndexOrThrow(_cursor, "temperatureC");
          final List<TemperatureLogEntity> _result = new ArrayList<TemperatureLogEntity>(_cursor.getCount());
          while (_cursor.moveToNext()) {
            final TemperatureLogEntity _item;
            final long _tmpId;
            _tmpId = _cursor.getLong(_cursorIndexOfId);
            final String _tmpDeviceKey;
            _tmpDeviceKey = _cursor.getString(_cursorIndexOfDeviceKey);
            final long _tmpTimestampEpochMs;
            _tmpTimestampEpochMs = _cursor.getLong(_cursorIndexOfTimestampEpochMs);
            final float _tmpTemperatureC;
            _tmpTemperatureC = _cursor.getFloat(_cursorIndexOfTemperatureC);
            _item = new TemperatureLogEntity(_tmpId,_tmpDeviceKey,_tmpTimestampEpochMs,_tmpTemperatureC);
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

  @NonNull
  public static List<Class<?>> getRequiredConverters() {
    return Collections.emptyList();
  }
}

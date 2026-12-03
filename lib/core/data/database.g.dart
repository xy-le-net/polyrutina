// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $JournalTable extends Journal with TableInfo<$JournalTable, JournalData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _originIdMeta = const VerificationMeta(
    'originId',
  );
  @override
  late final GeneratedColumn<int> originId = GeneratedColumn<int>(
    'origin_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _flagsMeta = const VerificationMeta('flags');
  @override
  late final GeneratedColumn<int> flags = GeneratedColumn<int>(
    'flags',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    originId,
    seq,
    time,
    flags,
    type,
    body,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('origin_id')) {
      context.handle(
        _originIdMeta,
        originId.isAcceptableOrUnknown(data['origin_id']!, _originIdMeta),
      );
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    } else if (isInserting) {
      context.missing(_timeMeta);
    }
    if (data.containsKey('flags')) {
      context.handle(
        _flagsMeta,
        flags.isAcceptableOrUnknown(data['flags']!, _flagsMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JournalData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      originId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      flags: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}flags'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
    );
  }

  @override
  $JournalTable createAlias(String alias) {
    return $JournalTable(attachedDatabase, alias);
  }
}

class JournalData extends DataClass implements Insertable<JournalData> {
  final int id;
  final int originId;
  final int seq;
  final int time;
  final int flags;
  final int type;
  final String body;
  const JournalData({
    required this.id,
    required this.originId,
    required this.seq,
    required this.time,
    required this.flags,
    required this.type,
    required this.body,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['origin_id'] = Variable<int>(originId);
    map['seq'] = Variable<int>(seq);
    map['time'] = Variable<int>(time);
    map['flags'] = Variable<int>(flags);
    map['type'] = Variable<int>(type);
    map['body'] = Variable<String>(body);
    return map;
  }

  JournalCompanion toCompanion(bool nullToAbsent) {
    return JournalCompanion(
      id: Value(id),
      originId: Value(originId),
      seq: Value(seq),
      time: Value(time),
      flags: Value(flags),
      type: Value(type),
      body: Value(body),
    );
  }

  factory JournalData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalData(
      id: serializer.fromJson<int>(json['id']),
      originId: serializer.fromJson<int>(json['originId']),
      seq: serializer.fromJson<int>(json['seq']),
      time: serializer.fromJson<int>(json['time']),
      flags: serializer.fromJson<int>(json['flags']),
      type: serializer.fromJson<int>(json['type']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'originId': serializer.toJson<int>(originId),
      'seq': serializer.toJson<int>(seq),
      'time': serializer.toJson<int>(time),
      'flags': serializer.toJson<int>(flags),
      'type': serializer.toJson<int>(type),
      'body': serializer.toJson<String>(body),
    };
  }

  JournalData copyWith({
    int? id,
    int? originId,
    int? seq,
    int? time,
    int? flags,
    int? type,
    String? body,
  }) => JournalData(
    id: id ?? this.id,
    originId: originId ?? this.originId,
    seq: seq ?? this.seq,
    time: time ?? this.time,
    flags: flags ?? this.flags,
    type: type ?? this.type,
    body: body ?? this.body,
  );
  JournalData copyWithCompanion(JournalCompanion data) {
    return JournalData(
      id: data.id.present ? data.id.value : this.id,
      originId: data.originId.present ? data.originId.value : this.originId,
      seq: data.seq.present ? data.seq.value : this.seq,
      time: data.time.present ? data.time.value : this.time,
      flags: data.flags.present ? data.flags.value : this.flags,
      type: data.type.present ? data.type.value : this.type,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalData(')
          ..write('id: $id, ')
          ..write('originId: $originId, ')
          ..write('seq: $seq, ')
          ..write('time: $time, ')
          ..write('flags: $flags, ')
          ..write('type: $type, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, originId, seq, time, flags, type, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalData &&
          other.id == this.id &&
          other.originId == this.originId &&
          other.seq == this.seq &&
          other.time == this.time &&
          other.flags == this.flags &&
          other.type == this.type &&
          other.body == this.body);
}

class JournalCompanion extends UpdateCompanion<JournalData> {
  final Value<int> id;
  final Value<int> originId;
  final Value<int> seq;
  final Value<int> time;
  final Value<int> flags;
  final Value<int> type;
  final Value<String> body;
  const JournalCompanion({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    this.time = const Value.absent(),
    this.flags = const Value.absent(),
    this.type = const Value.absent(),
    this.body = const Value.absent(),
  });
  JournalCompanion.insert({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    required int time,
    this.flags = const Value.absent(),
    required int type,
    required String body,
  }) : time = Value(time),
       type = Value(type),
       body = Value(body);
  static Insertable<JournalData> custom({
    Expression<int>? id,
    Expression<int>? originId,
    Expression<int>? seq,
    Expression<int>? time,
    Expression<int>? flags,
    Expression<int>? type,
    Expression<String>? body,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originId != null) 'origin_id': originId,
      if (seq != null) 'seq': seq,
      if (time != null) 'time': time,
      if (flags != null) 'flags': flags,
      if (type != null) 'type': type,
      if (body != null) 'body': body,
    });
  }

  JournalCompanion copyWith({
    Value<int>? id,
    Value<int>? originId,
    Value<int>? seq,
    Value<int>? time,
    Value<int>? flags,
    Value<int>? type,
    Value<String>? body,
  }) {
    return JournalCompanion(
      id: id ?? this.id,
      originId: originId ?? this.originId,
      seq: seq ?? this.seq,
      time: time ?? this.time,
      flags: flags ?? this.flags,
      type: type ?? this.type,
      body: body ?? this.body,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (originId.present) {
      map['origin_id'] = Variable<int>(originId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (flags.present) {
      map['flags'] = Variable<int>(flags.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalCompanion(')
          ..write('id: $id, ')
          ..write('originId: $originId, ')
          ..write('seq: $seq, ')
          ..write('time: $time, ')
          ..write('flags: $flags, ')
          ..write('type: $type, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }
}

class $JournalOriginsTable extends JournalOrigins
    with TableInfo<$JournalOriginsTable, JournalOrigin> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalOriginsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _originKeyMeta = const VerificationMeta(
    'originKey',
  );
  @override
  late final GeneratedColumn<String> originKey = GeneratedColumn<String>(
    'origin_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isLocalMeta = const VerificationMeta(
    'isLocal',
  );
  @override
  late final GeneratedColumn<bool> isLocal = GeneratedColumn<bool>(
    'is_local',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_local" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _identityFingerprintMeta =
      const VerificationMeta('identityFingerprint');
  @override
  late final GeneratedColumn<String> identityFingerprint =
      GeneratedColumn<String>(
        'identity_fingerprint',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _nextSeqMeta = const VerificationMeta(
    'nextSeq',
  );
  @override
  late final GeneratedColumn<int> nextSeq = GeneratedColumn<int>(
    'next_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    originKey,
    isLocal,
    identityFingerprint,
    nextSeq,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_origins';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalOrigin> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('origin_key')) {
      context.handle(
        _originKeyMeta,
        originKey.isAcceptableOrUnknown(data['origin_key']!, _originKeyMeta),
      );
    }
    if (data.containsKey('is_local')) {
      context.handle(
        _isLocalMeta,
        isLocal.isAcceptableOrUnknown(data['is_local']!, _isLocalMeta),
      );
    }
    if (data.containsKey('identity_fingerprint')) {
      context.handle(
        _identityFingerprintMeta,
        identityFingerprint.isAcceptableOrUnknown(
          data['identity_fingerprint']!,
          _identityFingerprintMeta,
        ),
      );
    }
    if (data.containsKey('next_seq')) {
      context.handle(
        _nextSeqMeta,
        nextSeq.isAcceptableOrUnknown(data['next_seq']!, _nextSeqMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JournalOrigin map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalOrigin(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      originKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_key'],
      ),
      isLocal: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_local'],
      )!,
      identityFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}identity_fingerprint'],
      ),
      nextSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_seq'],
      )!,
    );
  }

  @override
  $JournalOriginsTable createAlias(String alias) {
    return $JournalOriginsTable(attachedDatabase, alias);
  }
}

class JournalOrigin extends DataClass implements Insertable<JournalOrigin> {
  final int id;
  final String? originKey;
  final bool isLocal;
  final String? identityFingerprint;
  final int nextSeq;
  const JournalOrigin({
    required this.id,
    this.originKey,
    required this.isLocal,
    this.identityFingerprint,
    required this.nextSeq,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || originKey != null) {
      map['origin_key'] = Variable<String>(originKey);
    }
    map['is_local'] = Variable<bool>(isLocal);
    if (!nullToAbsent || identityFingerprint != null) {
      map['identity_fingerprint'] = Variable<String>(identityFingerprint);
    }
    map['next_seq'] = Variable<int>(nextSeq);
    return map;
  }

  JournalOriginsCompanion toCompanion(bool nullToAbsent) {
    return JournalOriginsCompanion(
      id: Value(id),
      originKey: originKey == null && nullToAbsent
          ? const Value.absent()
          : Value(originKey),
      isLocal: Value(isLocal),
      identityFingerprint: identityFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(identityFingerprint),
      nextSeq: Value(nextSeq),
    );
  }

  factory JournalOrigin.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalOrigin(
      id: serializer.fromJson<int>(json['id']),
      originKey: serializer.fromJson<String?>(json['originKey']),
      isLocal: serializer.fromJson<bool>(json['isLocal']),
      identityFingerprint: serializer.fromJson<String?>(
        json['identityFingerprint'],
      ),
      nextSeq: serializer.fromJson<int>(json['nextSeq']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'originKey': serializer.toJson<String?>(originKey),
      'isLocal': serializer.toJson<bool>(isLocal),
      'identityFingerprint': serializer.toJson<String?>(identityFingerprint),
      'nextSeq': serializer.toJson<int>(nextSeq),
    };
  }

  JournalOrigin copyWith({
    int? id,
    Value<String?> originKey = const Value.absent(),
    bool? isLocal,
    Value<String?> identityFingerprint = const Value.absent(),
    int? nextSeq,
  }) => JournalOrigin(
    id: id ?? this.id,
    originKey: originKey.present ? originKey.value : this.originKey,
    isLocal: isLocal ?? this.isLocal,
    identityFingerprint: identityFingerprint.present
        ? identityFingerprint.value
        : this.identityFingerprint,
    nextSeq: nextSeq ?? this.nextSeq,
  );
  JournalOrigin copyWithCompanion(JournalOriginsCompanion data) {
    return JournalOrigin(
      id: data.id.present ? data.id.value : this.id,
      originKey: data.originKey.present ? data.originKey.value : this.originKey,
      isLocal: data.isLocal.present ? data.isLocal.value : this.isLocal,
      identityFingerprint: data.identityFingerprint.present
          ? data.identityFingerprint.value
          : this.identityFingerprint,
      nextSeq: data.nextSeq.present ? data.nextSeq.value : this.nextSeq,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalOrigin(')
          ..write('id: $id, ')
          ..write('originKey: $originKey, ')
          ..write('isLocal: $isLocal, ')
          ..write('identityFingerprint: $identityFingerprint, ')
          ..write('nextSeq: $nextSeq')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, originKey, isLocal, identityFingerprint, nextSeq);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalOrigin &&
          other.id == this.id &&
          other.originKey == this.originKey &&
          other.isLocal == this.isLocal &&
          other.identityFingerprint == this.identityFingerprint &&
          other.nextSeq == this.nextSeq);
}

class JournalOriginsCompanion extends UpdateCompanion<JournalOrigin> {
  final Value<int> id;
  final Value<String?> originKey;
  final Value<bool> isLocal;
  final Value<String?> identityFingerprint;
  final Value<int> nextSeq;
  const JournalOriginsCompanion({
    this.id = const Value.absent(),
    this.originKey = const Value.absent(),
    this.isLocal = const Value.absent(),
    this.identityFingerprint = const Value.absent(),
    this.nextSeq = const Value.absent(),
  });
  JournalOriginsCompanion.insert({
    this.id = const Value.absent(),
    this.originKey = const Value.absent(),
    this.isLocal = const Value.absent(),
    this.identityFingerprint = const Value.absent(),
    this.nextSeq = const Value.absent(),
  });
  static Insertable<JournalOrigin> custom({
    Expression<int>? id,
    Expression<String>? originKey,
    Expression<bool>? isLocal,
    Expression<String>? identityFingerprint,
    Expression<int>? nextSeq,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originKey != null) 'origin_key': originKey,
      if (isLocal != null) 'is_local': isLocal,
      if (identityFingerprint != null)
        'identity_fingerprint': identityFingerprint,
      if (nextSeq != null) 'next_seq': nextSeq,
    });
  }

  JournalOriginsCompanion copyWith({
    Value<int>? id,
    Value<String?>? originKey,
    Value<bool>? isLocal,
    Value<String?>? identityFingerprint,
    Value<int>? nextSeq,
  }) {
    return JournalOriginsCompanion(
      id: id ?? this.id,
      originKey: originKey ?? this.originKey,
      isLocal: isLocal ?? this.isLocal,
      identityFingerprint: identityFingerprint ?? this.identityFingerprint,
      nextSeq: nextSeq ?? this.nextSeq,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (originKey.present) {
      map['origin_key'] = Variable<String>(originKey.value);
    }
    if (isLocal.present) {
      map['is_local'] = Variable<bool>(isLocal.value);
    }
    if (identityFingerprint.present) {
      map['identity_fingerprint'] = Variable<String>(identityFingerprint.value);
    }
    if (nextSeq.present) {
      map['next_seq'] = Variable<int>(nextSeq.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalOriginsCompanion(')
          ..write('id: $id, ')
          ..write('originKey: $originKey, ')
          ..write('isLocal: $isLocal, ')
          ..write('identityFingerprint: $identityFingerprint, ')
          ..write('nextSeq: $nextSeq')
          ..write(')'))
        .toString();
  }
}

class $JournalDeadLettersTable extends JournalDeadLetters
    with TableInfo<$JournalDeadLettersTable, JournalDeadLetter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalDeadLettersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _originIdMeta = const VerificationMeta(
    'originId',
  );
  @override
  late final GeneratedColumn<int> originId = GeneratedColumn<int>(
    'origin_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceJournalIdMeta = const VerificationMeta(
    'sourceJournalId',
  );
  @override
  late final GeneratedColumn<int> sourceJournalId = GeneratedColumn<int>(
    'source_journal_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectionMeta = const VerificationMeta(
    'projection',
  );
  @override
  late final GeneratedColumn<String> projection = GeneratedColumn<String>(
    'projection',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stageMeta = const VerificationMeta('stage');
  @override
  late final GeneratedColumn<String> stage = GeneratedColumn<String>(
    'stage',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _failedAtMeta = const VerificationMeta(
    'failedAt',
  );
  @override
  late final GeneratedColumn<int> failedAt = GeneratedColumn<int>(
    'failed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _resolvedAtMeta = const VerificationMeta(
    'resolvedAt',
  );
  @override
  late final GeneratedColumn<int> resolvedAt = GeneratedColumn<int>(
    'resolved_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    originId,
    seq,
    sourceJournalId,
    projection,
    stage,
    error,
    failedAt,
    attempts,
    resolvedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_dead_letters';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalDeadLetter> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('origin_id')) {
      context.handle(
        _originIdMeta,
        originId.isAcceptableOrUnknown(data['origin_id']!, _originIdMeta),
      );
    } else if (isInserting) {
      context.missing(_originIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('source_journal_id')) {
      context.handle(
        _sourceJournalIdMeta,
        sourceJournalId.isAcceptableOrUnknown(
          data['source_journal_id']!,
          _sourceJournalIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceJournalIdMeta);
    }
    if (data.containsKey('projection')) {
      context.handle(
        _projectionMeta,
        projection.isAcceptableOrUnknown(data['projection']!, _projectionMeta),
      );
    } else if (isInserting) {
      context.missing(_projectionMeta);
    }
    if (data.containsKey('stage')) {
      context.handle(
        _stageMeta,
        stage.isAcceptableOrUnknown(data['stage']!, _stageMeta),
      );
    } else if (isInserting) {
      context.missing(_stageMeta);
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    } else if (isInserting) {
      context.missing(_errorMeta);
    }
    if (data.containsKey('failed_at')) {
      context.handle(
        _failedAtMeta,
        failedAt.isAcceptableOrUnknown(data['failed_at']!, _failedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_failedAtMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('resolved_at')) {
      context.handle(
        _resolvedAtMeta,
        resolvedAt.isAcceptableOrUnknown(data['resolved_at']!, _resolvedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JournalDeadLetter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalDeadLetter(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      originId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      sourceJournalId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_journal_id'],
      )!,
      projection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}projection'],
      )!,
      stage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stage'],
      )!,
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      )!,
      failedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}failed_at'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resolved_at'],
      ),
    );
  }

  @override
  $JournalDeadLettersTable createAlias(String alias) {
    return $JournalDeadLettersTable(attachedDatabase, alias);
  }
}

class JournalDeadLetter extends DataClass
    implements Insertable<JournalDeadLetter> {
  final int id;
  final int originId;
  final int seq;
  final int sourceJournalId;
  final String projection;
  final String stage;
  final String error;
  final int failedAt;
  final int attempts;
  final int? resolvedAt;
  const JournalDeadLetter({
    required this.id,
    required this.originId,
    required this.seq,
    required this.sourceJournalId,
    required this.projection,
    required this.stage,
    required this.error,
    required this.failedAt,
    required this.attempts,
    this.resolvedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['origin_id'] = Variable<int>(originId);
    map['seq'] = Variable<int>(seq);
    map['source_journal_id'] = Variable<int>(sourceJournalId);
    map['projection'] = Variable<String>(projection);
    map['stage'] = Variable<String>(stage);
    map['error'] = Variable<String>(error);
    map['failed_at'] = Variable<int>(failedAt);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<int>(resolvedAt);
    }
    return map;
  }

  JournalDeadLettersCompanion toCompanion(bool nullToAbsent) {
    return JournalDeadLettersCompanion(
      id: Value(id),
      originId: Value(originId),
      seq: Value(seq),
      sourceJournalId: Value(sourceJournalId),
      projection: Value(projection),
      stage: Value(stage),
      error: Value(error),
      failedAt: Value(failedAt),
      attempts: Value(attempts),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
    );
  }

  factory JournalDeadLetter.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalDeadLetter(
      id: serializer.fromJson<int>(json['id']),
      originId: serializer.fromJson<int>(json['originId']),
      seq: serializer.fromJson<int>(json['seq']),
      sourceJournalId: serializer.fromJson<int>(json['sourceJournalId']),
      projection: serializer.fromJson<String>(json['projection']),
      stage: serializer.fromJson<String>(json['stage']),
      error: serializer.fromJson<String>(json['error']),
      failedAt: serializer.fromJson<int>(json['failedAt']),
      attempts: serializer.fromJson<int>(json['attempts']),
      resolvedAt: serializer.fromJson<int?>(json['resolvedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'originId': serializer.toJson<int>(originId),
      'seq': serializer.toJson<int>(seq),
      'sourceJournalId': serializer.toJson<int>(sourceJournalId),
      'projection': serializer.toJson<String>(projection),
      'stage': serializer.toJson<String>(stage),
      'error': serializer.toJson<String>(error),
      'failedAt': serializer.toJson<int>(failedAt),
      'attempts': serializer.toJson<int>(attempts),
      'resolvedAt': serializer.toJson<int?>(resolvedAt),
    };
  }

  JournalDeadLetter copyWith({
    int? id,
    int? originId,
    int? seq,
    int? sourceJournalId,
    String? projection,
    String? stage,
    String? error,
    int? failedAt,
    int? attempts,
    Value<int?> resolvedAt = const Value.absent(),
  }) => JournalDeadLetter(
    id: id ?? this.id,
    originId: originId ?? this.originId,
    seq: seq ?? this.seq,
    sourceJournalId: sourceJournalId ?? this.sourceJournalId,
    projection: projection ?? this.projection,
    stage: stage ?? this.stage,
    error: error ?? this.error,
    failedAt: failedAt ?? this.failedAt,
    attempts: attempts ?? this.attempts,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
  );
  JournalDeadLetter copyWithCompanion(JournalDeadLettersCompanion data) {
    return JournalDeadLetter(
      id: data.id.present ? data.id.value : this.id,
      originId: data.originId.present ? data.originId.value : this.originId,
      seq: data.seq.present ? data.seq.value : this.seq,
      sourceJournalId: data.sourceJournalId.present
          ? data.sourceJournalId.value
          : this.sourceJournalId,
      projection: data.projection.present
          ? data.projection.value
          : this.projection,
      stage: data.stage.present ? data.stage.value : this.stage,
      error: data.error.present ? data.error.value : this.error,
      failedAt: data.failedAt.present ? data.failedAt.value : this.failedAt,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalDeadLetter(')
          ..write('id: $id, ')
          ..write('originId: $originId, ')
          ..write('seq: $seq, ')
          ..write('sourceJournalId: $sourceJournalId, ')
          ..write('projection: $projection, ')
          ..write('stage: $stage, ')
          ..write('error: $error, ')
          ..write('failedAt: $failedAt, ')
          ..write('attempts: $attempts, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    originId,
    seq,
    sourceJournalId,
    projection,
    stage,
    error,
    failedAt,
    attempts,
    resolvedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalDeadLetter &&
          other.id == this.id &&
          other.originId == this.originId &&
          other.seq == this.seq &&
          other.sourceJournalId == this.sourceJournalId &&
          other.projection == this.projection &&
          other.stage == this.stage &&
          other.error == this.error &&
          other.failedAt == this.failedAt &&
          other.attempts == this.attempts &&
          other.resolvedAt == this.resolvedAt);
}

class JournalDeadLettersCompanion extends UpdateCompanion<JournalDeadLetter> {
  final Value<int> id;
  final Value<int> originId;
  final Value<int> seq;
  final Value<int> sourceJournalId;
  final Value<String> projection;
  final Value<String> stage;
  final Value<String> error;
  final Value<int> failedAt;
  final Value<int> attempts;
  final Value<int?> resolvedAt;
  const JournalDeadLettersCompanion({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    this.sourceJournalId = const Value.absent(),
    this.projection = const Value.absent(),
    this.stage = const Value.absent(),
    this.error = const Value.absent(),
    this.failedAt = const Value.absent(),
    this.attempts = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  });
  JournalDeadLettersCompanion.insert({
    this.id = const Value.absent(),
    required int originId,
    required int seq,
    required int sourceJournalId,
    required String projection,
    required String stage,
    required String error,
    required int failedAt,
    this.attempts = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  }) : originId = Value(originId),
       seq = Value(seq),
       sourceJournalId = Value(sourceJournalId),
       projection = Value(projection),
       stage = Value(stage),
       error = Value(error),
       failedAt = Value(failedAt);
  static Insertable<JournalDeadLetter> custom({
    Expression<int>? id,
    Expression<int>? originId,
    Expression<int>? seq,
    Expression<int>? sourceJournalId,
    Expression<String>? projection,
    Expression<String>? stage,
    Expression<String>? error,
    Expression<int>? failedAt,
    Expression<int>? attempts,
    Expression<int>? resolvedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originId != null) 'origin_id': originId,
      if (seq != null) 'seq': seq,
      if (sourceJournalId != null) 'source_journal_id': sourceJournalId,
      if (projection != null) 'projection': projection,
      if (stage != null) 'stage': stage,
      if (error != null) 'error': error,
      if (failedAt != null) 'failed_at': failedAt,
      if (attempts != null) 'attempts': attempts,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
    });
  }

  JournalDeadLettersCompanion copyWith({
    Value<int>? id,
    Value<int>? originId,
    Value<int>? seq,
    Value<int>? sourceJournalId,
    Value<String>? projection,
    Value<String>? stage,
    Value<String>? error,
    Value<int>? failedAt,
    Value<int>? attempts,
    Value<int?>? resolvedAt,
  }) {
    return JournalDeadLettersCompanion(
      id: id ?? this.id,
      originId: originId ?? this.originId,
      seq: seq ?? this.seq,
      sourceJournalId: sourceJournalId ?? this.sourceJournalId,
      projection: projection ?? this.projection,
      stage: stage ?? this.stage,
      error: error ?? this.error,
      failedAt: failedAt ?? this.failedAt,
      attempts: attempts ?? this.attempts,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (originId.present) {
      map['origin_id'] = Variable<int>(originId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (sourceJournalId.present) {
      map['source_journal_id'] = Variable<int>(sourceJournalId.value);
    }
    if (projection.present) {
      map['projection'] = Variable<String>(projection.value);
    }
    if (stage.present) {
      map['stage'] = Variable<String>(stage.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (failedAt.present) {
      map['failed_at'] = Variable<int>(failedAt.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<int>(resolvedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalDeadLettersCompanion(')
          ..write('id: $id, ')
          ..write('originId: $originId, ')
          ..write('seq: $seq, ')
          ..write('sourceJournalId: $sourceJournalId, ')
          ..write('projection: $projection, ')
          ..write('stage: $stage, ')
          ..write('error: $error, ')
          ..write('failedAt: $failedAt, ')
          ..write('attempts: $attempts, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }
}

class $JournalProjectionHealthTable extends JournalProjectionHealth
    with TableInfo<$JournalProjectionHealthTable, JournalProjectionHealthData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalProjectionHealthTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _projectionMeta = const VerificationMeta(
    'projection',
  );
  @override
  late final GeneratedColumn<String> projection = GeneratedColumn<String>(
    'projection',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDegradedMeta = const VerificationMeta(
    'isDegraded',
  );
  @override
  late final GeneratedColumn<bool> isDegraded = GeneratedColumn<bool>(
    'is_degraded',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_degraded" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _failedJournalIdMeta = const VerificationMeta(
    'failedJournalId',
  );
  @override
  late final GeneratedColumn<int> failedJournalId = GeneratedColumn<int>(
    'failed_journal_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    projection,
    isDegraded,
    failedJournalId,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_projection_health';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalProjectionHealthData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('projection')) {
      context.handle(
        _projectionMeta,
        projection.isAcceptableOrUnknown(data['projection']!, _projectionMeta),
      );
    } else if (isInserting) {
      context.missing(_projectionMeta);
    }
    if (data.containsKey('is_degraded')) {
      context.handle(
        _isDegradedMeta,
        isDegraded.isAcceptableOrUnknown(data['is_degraded']!, _isDegradedMeta),
      );
    }
    if (data.containsKey('failed_journal_id')) {
      context.handle(
        _failedJournalIdMeta,
        failedJournalId.isAcceptableOrUnknown(
          data['failed_journal_id']!,
          _failedJournalIdMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {projection};
  @override
  JournalProjectionHealthData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalProjectionHealthData(
      projection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}projection'],
      )!,
      isDegraded: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_degraded'],
      )!,
      failedJournalId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}failed_journal_id'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $JournalProjectionHealthTable createAlias(String alias) {
    return $JournalProjectionHealthTable(attachedDatabase, alias);
  }
}

class JournalProjectionHealthData extends DataClass
    implements Insertable<JournalProjectionHealthData> {
  final String projection;
  final bool isDegraded;
  final int? failedJournalId;
  final int updatedAt;
  const JournalProjectionHealthData({
    required this.projection,
    required this.isDegraded,
    this.failedJournalId,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['projection'] = Variable<String>(projection);
    map['is_degraded'] = Variable<bool>(isDegraded);
    if (!nullToAbsent || failedJournalId != null) {
      map['failed_journal_id'] = Variable<int>(failedJournalId);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  JournalProjectionHealthCompanion toCompanion(bool nullToAbsent) {
    return JournalProjectionHealthCompanion(
      projection: Value(projection),
      isDegraded: Value(isDegraded),
      failedJournalId: failedJournalId == null && nullToAbsent
          ? const Value.absent()
          : Value(failedJournalId),
      updatedAt: Value(updatedAt),
    );
  }

  factory JournalProjectionHealthData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalProjectionHealthData(
      projection: serializer.fromJson<String>(json['projection']),
      isDegraded: serializer.fromJson<bool>(json['isDegraded']),
      failedJournalId: serializer.fromJson<int?>(json['failedJournalId']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'projection': serializer.toJson<String>(projection),
      'isDegraded': serializer.toJson<bool>(isDegraded),
      'failedJournalId': serializer.toJson<int?>(failedJournalId),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  JournalProjectionHealthData copyWith({
    String? projection,
    bool? isDegraded,
    Value<int?> failedJournalId = const Value.absent(),
    int? updatedAt,
  }) => JournalProjectionHealthData(
    projection: projection ?? this.projection,
    isDegraded: isDegraded ?? this.isDegraded,
    failedJournalId: failedJournalId.present
        ? failedJournalId.value
        : this.failedJournalId,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  JournalProjectionHealthData copyWithCompanion(
    JournalProjectionHealthCompanion data,
  ) {
    return JournalProjectionHealthData(
      projection: data.projection.present
          ? data.projection.value
          : this.projection,
      isDegraded: data.isDegraded.present
          ? data.isDegraded.value
          : this.isDegraded,
      failedJournalId: data.failedJournalId.present
          ? data.failedJournalId.value
          : this.failedJournalId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalProjectionHealthData(')
          ..write('projection: $projection, ')
          ..write('isDegraded: $isDegraded, ')
          ..write('failedJournalId: $failedJournalId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(projection, isDegraded, failedJournalId, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalProjectionHealthData &&
          other.projection == this.projection &&
          other.isDegraded == this.isDegraded &&
          other.failedJournalId == this.failedJournalId &&
          other.updatedAt == this.updatedAt);
}

class JournalProjectionHealthCompanion
    extends UpdateCompanion<JournalProjectionHealthData> {
  final Value<String> projection;
  final Value<bool> isDegraded;
  final Value<int?> failedJournalId;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const JournalProjectionHealthCompanion({
    this.projection = const Value.absent(),
    this.isDegraded = const Value.absent(),
    this.failedJournalId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JournalProjectionHealthCompanion.insert({
    required String projection,
    this.isDegraded = const Value.absent(),
    this.failedJournalId = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : projection = Value(projection),
       updatedAt = Value(updatedAt);
  static Insertable<JournalProjectionHealthData> custom({
    Expression<String>? projection,
    Expression<bool>? isDegraded,
    Expression<int>? failedJournalId,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (projection != null) 'projection': projection,
      if (isDegraded != null) 'is_degraded': isDegraded,
      if (failedJournalId != null) 'failed_journal_id': failedJournalId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JournalProjectionHealthCompanion copyWith({
    Value<String>? projection,
    Value<bool>? isDegraded,
    Value<int?>? failedJournalId,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return JournalProjectionHealthCompanion(
      projection: projection ?? this.projection,
      isDegraded: isDegraded ?? this.isDegraded,
      failedJournalId: failedJournalId ?? this.failedJournalId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (projection.present) {
      map['projection'] = Variable<String>(projection.value);
    }
    if (isDegraded.present) {
      map['is_degraded'] = Variable<bool>(isDegraded.value);
    }
    if (failedJournalId.present) {
      map['failed_journal_id'] = Variable<int>(failedJournalId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalProjectionHealthCompanion(')
          ..write('projection: $projection, ')
          ..write('isDegraded: $isDegraded, ')
          ..write('failedJournalId: $failedJournalId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDb extends GeneratedDatabase {
  _$AppDb(QueryExecutor e) : super(e);
  $AppDbManager get managers => $AppDbManager(this);
  late final $JournalTable journal = $JournalTable(this);
  late final $JournalOriginsTable journalOrigins = $JournalOriginsTable(this);
  late final $JournalDeadLettersTable journalDeadLetters =
      $JournalDeadLettersTable(this);
  late final $JournalProjectionHealthTable journalProjectionHealth =
      $JournalProjectionHealthTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    journal,
    journalOrigins,
    journalDeadLetters,
    journalProjectionHealth,
  ];
}

typedef $$JournalTableCreateCompanionBuilder =
    JournalCompanion Function({
      Value<int> id,
      Value<int> originId,
      Value<int> seq,
      required int time,
      Value<int> flags,
      required int type,
      required String body,
    });
typedef $$JournalTableUpdateCompanionBuilder =
    JournalCompanion Function({
      Value<int> id,
      Value<int> originId,
      Value<int> seq,
      Value<int> time,
      Value<int> flags,
      Value<int> type,
      Value<String> body,
    });

class $$JournalTableFilterComposer extends Composer<_$AppDb, $JournalTable> {
  $$JournalTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originId => $composableBuilder(
    column: $table.originId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get flags => $composableBuilder(
    column: $table.flags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalTableOrderingComposer extends Composer<_$AppDb, $JournalTable> {
  $$JournalTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originId => $composableBuilder(
    column: $table.originId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get flags => $composableBuilder(
    column: $table.flags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalTableAnnotationComposer
    extends Composer<_$AppDb, $JournalTable> {
  $$JournalTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get originId =>
      $composableBuilder(column: $table.originId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<int> get flags =>
      $composableBuilder(column: $table.flags, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$JournalTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $JournalTable,
          JournalData,
          $$JournalTableFilterComposer,
          $$JournalTableOrderingComposer,
          $$JournalTableAnnotationComposer,
          $$JournalTableCreateCompanionBuilder,
          $$JournalTableUpdateCompanionBuilder,
          (JournalData, BaseReferences<_$AppDb, $JournalTable, JournalData>),
          JournalData,
          PrefetchHooks Function()
        > {
  $$JournalTableTableManager(_$AppDb db, $JournalTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JournalTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> originId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<int> flags = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String> body = const Value.absent(),
              }) => JournalCompanion(
                id: id,
                originId: originId,
                seq: seq,
                time: time,
                flags: flags,
                type: type,
                body: body,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> originId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                required int time,
                Value<int> flags = const Value.absent(),
                required int type,
                required String body,
              }) => JournalCompanion.insert(
                id: id,
                originId: originId,
                seq: seq,
                time: time,
                flags: flags,
                type: type,
                body: body,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JournalTable, JournalData>(table),
                  BaseReferences<_$AppDb, $JournalTable, JournalData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $JournalTable,
      JournalData,
      $$JournalTableFilterComposer,
      $$JournalTableOrderingComposer,
      $$JournalTableAnnotationComposer,
      $$JournalTableCreateCompanionBuilder,
      $$JournalTableUpdateCompanionBuilder,
      (JournalData, BaseReferences<_$AppDb, $JournalTable, JournalData>),
      JournalData,
      PrefetchHooks Function()
    >;
typedef $$JournalOriginsTableCreateCompanionBuilder =
    JournalOriginsCompanion Function({
      Value<int> id,
      Value<String?> originKey,
      Value<bool> isLocal,
      Value<String?> identityFingerprint,
      Value<int> nextSeq,
    });
typedef $$JournalOriginsTableUpdateCompanionBuilder =
    JournalOriginsCompanion Function({
      Value<int> id,
      Value<String?> originKey,
      Value<bool> isLocal,
      Value<String?> identityFingerprint,
      Value<int> nextSeq,
    });

class $$JournalOriginsTableFilterComposer
    extends Composer<_$AppDb, $JournalOriginsTable> {
  $$JournalOriginsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originKey => $composableBuilder(
    column: $table.originKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isLocal => $composableBuilder(
    column: $table.isLocal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get identityFingerprint => $composableBuilder(
    column: $table.identityFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextSeq => $composableBuilder(
    column: $table.nextSeq,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalOriginsTableOrderingComposer
    extends Composer<_$AppDb, $JournalOriginsTable> {
  $$JournalOriginsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originKey => $composableBuilder(
    column: $table.originKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isLocal => $composableBuilder(
    column: $table.isLocal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get identityFingerprint => $composableBuilder(
    column: $table.identityFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextSeq => $composableBuilder(
    column: $table.nextSeq,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalOriginsTableAnnotationComposer
    extends Composer<_$AppDb, $JournalOriginsTable> {
  $$JournalOriginsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get originKey =>
      $composableBuilder(column: $table.originKey, builder: (column) => column);

  GeneratedColumn<bool> get isLocal =>
      $composableBuilder(column: $table.isLocal, builder: (column) => column);

  GeneratedColumn<String> get identityFingerprint => $composableBuilder(
    column: $table.identityFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextSeq =>
      $composableBuilder(column: $table.nextSeq, builder: (column) => column);
}

class $$JournalOriginsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $JournalOriginsTable,
          JournalOrigin,
          $$JournalOriginsTableFilterComposer,
          $$JournalOriginsTableOrderingComposer,
          $$JournalOriginsTableAnnotationComposer,
          $$JournalOriginsTableCreateCompanionBuilder,
          $$JournalOriginsTableUpdateCompanionBuilder,
          (
            JournalOrigin,
            BaseReferences<_$AppDb, $JournalOriginsTable, JournalOrigin>,
          ),
          JournalOrigin,
          PrefetchHooks Function()
        > {
  $$JournalOriginsTableTableManager(_$AppDb db, $JournalOriginsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalOriginsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalOriginsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JournalOriginsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> originKey = const Value.absent(),
                Value<bool> isLocal = const Value.absent(),
                Value<String?> identityFingerprint = const Value.absent(),
                Value<int> nextSeq = const Value.absent(),
              }) => JournalOriginsCompanion(
                id: id,
                originKey: originKey,
                isLocal: isLocal,
                identityFingerprint: identityFingerprint,
                nextSeq: nextSeq,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> originKey = const Value.absent(),
                Value<bool> isLocal = const Value.absent(),
                Value<String?> identityFingerprint = const Value.absent(),
                Value<int> nextSeq = const Value.absent(),
              }) => JournalOriginsCompanion.insert(
                id: id,
                originKey: originKey,
                isLocal: isLocal,
                identityFingerprint: identityFingerprint,
                nextSeq: nextSeq,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JournalOriginsTable, JournalOrigin>(table),
                  BaseReferences<_$AppDb, $JournalOriginsTable, JournalOrigin>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalOriginsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $JournalOriginsTable,
      JournalOrigin,
      $$JournalOriginsTableFilterComposer,
      $$JournalOriginsTableOrderingComposer,
      $$JournalOriginsTableAnnotationComposer,
      $$JournalOriginsTableCreateCompanionBuilder,
      $$JournalOriginsTableUpdateCompanionBuilder,
      (
        JournalOrigin,
        BaseReferences<_$AppDb, $JournalOriginsTable, JournalOrigin>,
      ),
      JournalOrigin,
      PrefetchHooks Function()
    >;
typedef $$JournalDeadLettersTableCreateCompanionBuilder =
    JournalDeadLettersCompanion Function({
      Value<int> id,
      required int originId,
      required int seq,
      required int sourceJournalId,
      required String projection,
      required String stage,
      required String error,
      required int failedAt,
      Value<int> attempts,
      Value<int?> resolvedAt,
    });
typedef $$JournalDeadLettersTableUpdateCompanionBuilder =
    JournalDeadLettersCompanion Function({
      Value<int> id,
      Value<int> originId,
      Value<int> seq,
      Value<int> sourceJournalId,
      Value<String> projection,
      Value<String> stage,
      Value<String> error,
      Value<int> failedAt,
      Value<int> attempts,
      Value<int?> resolvedAt,
    });

class $$JournalDeadLettersTableFilterComposer
    extends Composer<_$AppDb, $JournalDeadLettersTable> {
  $$JournalDeadLettersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originId => $composableBuilder(
    column: $table.originId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceJournalId => $composableBuilder(
    column: $table.sourceJournalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get projection => $composableBuilder(
    column: $table.projection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stage => $composableBuilder(
    column: $table.stage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get failedAt => $composableBuilder(
    column: $table.failedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalDeadLettersTableOrderingComposer
    extends Composer<_$AppDb, $JournalDeadLettersTable> {
  $$JournalDeadLettersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originId => $composableBuilder(
    column: $table.originId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceJournalId => $composableBuilder(
    column: $table.sourceJournalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get projection => $composableBuilder(
    column: $table.projection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stage => $composableBuilder(
    column: $table.stage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get failedAt => $composableBuilder(
    column: $table.failedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalDeadLettersTableAnnotationComposer
    extends Composer<_$AppDb, $JournalDeadLettersTable> {
  $$JournalDeadLettersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get originId =>
      $composableBuilder(column: $table.originId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<int> get sourceJournalId => $composableBuilder(
    column: $table.sourceJournalId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get projection => $composableBuilder(
    column: $table.projection,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stage =>
      $composableBuilder(column: $table.stage, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get failedAt =>
      $composableBuilder(column: $table.failedAt, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );
}

class $$JournalDeadLettersTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $JournalDeadLettersTable,
          JournalDeadLetter,
          $$JournalDeadLettersTableFilterComposer,
          $$JournalDeadLettersTableOrderingComposer,
          $$JournalDeadLettersTableAnnotationComposer,
          $$JournalDeadLettersTableCreateCompanionBuilder,
          $$JournalDeadLettersTableUpdateCompanionBuilder,
          (
            JournalDeadLetter,
            BaseReferences<
              _$AppDb,
              $JournalDeadLettersTable,
              JournalDeadLetter
            >,
          ),
          JournalDeadLetter,
          PrefetchHooks Function()
        > {
  $$JournalDeadLettersTableTableManager(
    _$AppDb db,
    $JournalDeadLettersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalDeadLettersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalDeadLettersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JournalDeadLettersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> originId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<int> sourceJournalId = const Value.absent(),
                Value<String> projection = const Value.absent(),
                Value<String> stage = const Value.absent(),
                Value<String> error = const Value.absent(),
                Value<int> failedAt = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
              }) => JournalDeadLettersCompanion(
                id: id,
                originId: originId,
                seq: seq,
                sourceJournalId: sourceJournalId,
                projection: projection,
                stage: stage,
                error: error,
                failedAt: failedAt,
                attempts: attempts,
                resolvedAt: resolvedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int originId,
                required int seq,
                required int sourceJournalId,
                required String projection,
                required String stage,
                required String error,
                required int failedAt,
                Value<int> attempts = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
              }) => JournalDeadLettersCompanion.insert(
                id: id,
                originId: originId,
                seq: seq,
                sourceJournalId: sourceJournalId,
                projection: projection,
                stage: stage,
                error: error,
                failedAt: failedAt,
                attempts: attempts,
                resolvedAt: resolvedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JournalDeadLettersTable, JournalDeadLetter>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDb,
                    $JournalDeadLettersTable,
                    JournalDeadLetter
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalDeadLettersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $JournalDeadLettersTable,
      JournalDeadLetter,
      $$JournalDeadLettersTableFilterComposer,
      $$JournalDeadLettersTableOrderingComposer,
      $$JournalDeadLettersTableAnnotationComposer,
      $$JournalDeadLettersTableCreateCompanionBuilder,
      $$JournalDeadLettersTableUpdateCompanionBuilder,
      (
        JournalDeadLetter,
        BaseReferences<_$AppDb, $JournalDeadLettersTable, JournalDeadLetter>,
      ),
      JournalDeadLetter,
      PrefetchHooks Function()
    >;
typedef $$JournalProjectionHealthTableCreateCompanionBuilder =
    JournalProjectionHealthCompanion Function({
      required String projection,
      Value<bool> isDegraded,
      Value<int?> failedJournalId,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$JournalProjectionHealthTableUpdateCompanionBuilder =
    JournalProjectionHealthCompanion Function({
      Value<String> projection,
      Value<bool> isDegraded,
      Value<int?> failedJournalId,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$JournalProjectionHealthTableFilterComposer
    extends Composer<_$AppDb, $JournalProjectionHealthTable> {
  $$JournalProjectionHealthTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get projection => $composableBuilder(
    column: $table.projection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDegraded => $composableBuilder(
    column: $table.isDegraded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get failedJournalId => $composableBuilder(
    column: $table.failedJournalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalProjectionHealthTableOrderingComposer
    extends Composer<_$AppDb, $JournalProjectionHealthTable> {
  $$JournalProjectionHealthTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get projection => $composableBuilder(
    column: $table.projection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDegraded => $composableBuilder(
    column: $table.isDegraded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get failedJournalId => $composableBuilder(
    column: $table.failedJournalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalProjectionHealthTableAnnotationComposer
    extends Composer<_$AppDb, $JournalProjectionHealthTable> {
  $$JournalProjectionHealthTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get projection => $composableBuilder(
    column: $table.projection,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDegraded => $composableBuilder(
    column: $table.isDegraded,
    builder: (column) => column,
  );

  GeneratedColumn<int> get failedJournalId => $composableBuilder(
    column: $table.failedJournalId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$JournalProjectionHealthTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $JournalProjectionHealthTable,
          JournalProjectionHealthData,
          $$JournalProjectionHealthTableFilterComposer,
          $$JournalProjectionHealthTableOrderingComposer,
          $$JournalProjectionHealthTableAnnotationComposer,
          $$JournalProjectionHealthTableCreateCompanionBuilder,
          $$JournalProjectionHealthTableUpdateCompanionBuilder,
          (
            JournalProjectionHealthData,
            BaseReferences<
              _$AppDb,
              $JournalProjectionHealthTable,
              JournalProjectionHealthData
            >,
          ),
          JournalProjectionHealthData,
          PrefetchHooks Function()
        > {
  $$JournalProjectionHealthTableTableManager(
    _$AppDb db,
    $JournalProjectionHealthTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalProjectionHealthTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$JournalProjectionHealthTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$JournalProjectionHealthTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> projection = const Value.absent(),
                Value<bool> isDegraded = const Value.absent(),
                Value<int?> failedJournalId = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalProjectionHealthCompanion(
                projection: projection,
                isDegraded: isDegraded,
                failedJournalId: failedJournalId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String projection,
                Value<bool> isDegraded = const Value.absent(),
                Value<int?> failedJournalId = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => JournalProjectionHealthCompanion.insert(
                projection: projection,
                isDegraded: isDegraded,
                failedJournalId: failedJournalId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $JournalProjectionHealthTable,
                    JournalProjectionHealthData
                  >(table),
                  BaseReferences<
                    _$AppDb,
                    $JournalProjectionHealthTable,
                    JournalProjectionHealthData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalProjectionHealthTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $JournalProjectionHealthTable,
      JournalProjectionHealthData,
      $$JournalProjectionHealthTableFilterComposer,
      $$JournalProjectionHealthTableOrderingComposer,
      $$JournalProjectionHealthTableAnnotationComposer,
      $$JournalProjectionHealthTableCreateCompanionBuilder,
      $$JournalProjectionHealthTableUpdateCompanionBuilder,
      (
        JournalProjectionHealthData,
        BaseReferences<
          _$AppDb,
          $JournalProjectionHealthTable,
          JournalProjectionHealthData
        >,
      ),
      JournalProjectionHealthData,
      PrefetchHooks Function()
    >;

class $AppDbManager {
  final _$AppDb _db;
  $AppDbManager(this._db);
  $$JournalTableTableManager get journal =>
      $$JournalTableTableManager(_db, _db.journal);
  $$JournalOriginsTableTableManager get journalOrigins =>
      $$JournalOriginsTableTableManager(_db, _db.journalOrigins);
  $$JournalDeadLettersTableTableManager get journalDeadLetters =>
      $$JournalDeadLettersTableTableManager(_db, _db.journalDeadLetters);
  $$JournalProjectionHealthTableTableManager get journalProjectionHealth =>
      $$JournalProjectionHealthTableTableManager(
        _db,
        _db.journalProjectionHealth,
      );
}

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
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<int> sourceId = GeneratedColumn<int>(
    'source_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
    sourceId,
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
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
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
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_id'],
      ),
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
  final int? sourceId;
  final int time;
  final int flags;
  final int type;
  final String body;
  const JournalData({
    required this.id,
    required this.originId,
    required this.seq,
    this.sourceId,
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
    if (!nullToAbsent || sourceId != null) {
      map['source_id'] = Variable<int>(sourceId);
    }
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
      sourceId: sourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceId),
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
      sourceId: serializer.fromJson<int?>(json['sourceId']),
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
      'sourceId': serializer.toJson<int?>(sourceId),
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
    Value<int?> sourceId = const Value.absent(),
    int? time,
    int? flags,
    int? type,
    String? body,
  }) => JournalData(
    id: id ?? this.id,
    originId: originId ?? this.originId,
    seq: seq ?? this.seq,
    sourceId: sourceId.present ? sourceId.value : this.sourceId,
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
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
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
          ..write('sourceId: $sourceId, ')
          ..write('time: $time, ')
          ..write('flags: $flags, ')
          ..write('type: $type, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, originId, seq, sourceId, time, flags, type, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalData &&
          other.id == this.id &&
          other.originId == this.originId &&
          other.seq == this.seq &&
          other.sourceId == this.sourceId &&
          other.time == this.time &&
          other.flags == this.flags &&
          other.type == this.type &&
          other.body == this.body);
}

class JournalCompanion extends UpdateCompanion<JournalData> {
  final Value<int> id;
  final Value<int> originId;
  final Value<int> seq;
  final Value<int?> sourceId;
  final Value<int> time;
  final Value<int> flags;
  final Value<int> type;
  final Value<String> body;
  const JournalCompanion({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.time = const Value.absent(),
    this.flags = const Value.absent(),
    this.type = const Value.absent(),
    this.body = const Value.absent(),
  });
  JournalCompanion.insert({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    this.sourceId = const Value.absent(),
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
    Expression<int>? sourceId,
    Expression<int>? time,
    Expression<int>? flags,
    Expression<int>? type,
    Expression<String>? body,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originId != null) 'origin_id': originId,
      if (seq != null) 'seq': seq,
      if (sourceId != null) 'source_id': sourceId,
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
    Value<int?>? sourceId,
    Value<int>? time,
    Value<int>? flags,
    Value<int>? type,
    Value<String>? body,
  }) {
    return JournalCompanion(
      id: id ?? this.id,
      originId: originId ?? this.originId,
      seq: seq ?? this.seq,
      sourceId: sourceId ?? this.sourceId,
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
    if (sourceId.present) {
      map['source_id'] = Variable<int>(sourceId.value);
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
          ..write('sourceId: $sourceId, ')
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('disputable'),
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    originId,
    seq,
    sourceJournalId,
    projection,
    kind,
    action,
    stage,
    error,
    failedAt,
    attempts,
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
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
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
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      ),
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
  final String kind;
  final String? action;
  final String stage;
  final String error;
  final int failedAt;
  final int attempts;
  const JournalDeadLetter({
    required this.id,
    required this.originId,
    required this.seq,
    required this.sourceJournalId,
    required this.projection,
    required this.kind,
    this.action,
    required this.stage,
    required this.error,
    required this.failedAt,
    required this.attempts,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['origin_id'] = Variable<int>(originId);
    map['seq'] = Variable<int>(seq);
    map['source_journal_id'] = Variable<int>(sourceJournalId);
    map['projection'] = Variable<String>(projection);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || action != null) {
      map['action'] = Variable<String>(action);
    }
    map['stage'] = Variable<String>(stage);
    map['error'] = Variable<String>(error);
    map['failed_at'] = Variable<int>(failedAt);
    map['attempts'] = Variable<int>(attempts);
    return map;
  }

  JournalDeadLettersCompanion toCompanion(bool nullToAbsent) {
    return JournalDeadLettersCompanion(
      id: Value(id),
      originId: Value(originId),
      seq: Value(seq),
      sourceJournalId: Value(sourceJournalId),
      projection: Value(projection),
      kind: Value(kind),
      action: action == null && nullToAbsent
          ? const Value.absent()
          : Value(action),
      stage: Value(stage),
      error: Value(error),
      failedAt: Value(failedAt),
      attempts: Value(attempts),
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
      kind: serializer.fromJson<String>(json['kind']),
      action: serializer.fromJson<String?>(json['action']),
      stage: serializer.fromJson<String>(json['stage']),
      error: serializer.fromJson<String>(json['error']),
      failedAt: serializer.fromJson<int>(json['failedAt']),
      attempts: serializer.fromJson<int>(json['attempts']),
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
      'kind': serializer.toJson<String>(kind),
      'action': serializer.toJson<String?>(action),
      'stage': serializer.toJson<String>(stage),
      'error': serializer.toJson<String>(error),
      'failedAt': serializer.toJson<int>(failedAt),
      'attempts': serializer.toJson<int>(attempts),
    };
  }

  JournalDeadLetter copyWith({
    int? id,
    int? originId,
    int? seq,
    int? sourceJournalId,
    String? projection,
    String? kind,
    Value<String?> action = const Value.absent(),
    String? stage,
    String? error,
    int? failedAt,
    int? attempts,
  }) => JournalDeadLetter(
    id: id ?? this.id,
    originId: originId ?? this.originId,
    seq: seq ?? this.seq,
    sourceJournalId: sourceJournalId ?? this.sourceJournalId,
    projection: projection ?? this.projection,
    kind: kind ?? this.kind,
    action: action.present ? action.value : this.action,
    stage: stage ?? this.stage,
    error: error ?? this.error,
    failedAt: failedAt ?? this.failedAt,
    attempts: attempts ?? this.attempts,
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
      kind: data.kind.present ? data.kind.value : this.kind,
      action: data.action.present ? data.action.value : this.action,
      stage: data.stage.present ? data.stage.value : this.stage,
      error: data.error.present ? data.error.value : this.error,
      failedAt: data.failedAt.present ? data.failedAt.value : this.failedAt,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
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
          ..write('kind: $kind, ')
          ..write('action: $action, ')
          ..write('stage: $stage, ')
          ..write('error: $error, ')
          ..write('failedAt: $failedAt, ')
          ..write('attempts: $attempts')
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
    kind,
    action,
    stage,
    error,
    failedAt,
    attempts,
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
          other.kind == this.kind &&
          other.action == this.action &&
          other.stage == this.stage &&
          other.error == this.error &&
          other.failedAt == this.failedAt &&
          other.attempts == this.attempts);
}

class JournalDeadLettersCompanion extends UpdateCompanion<JournalDeadLetter> {
  final Value<int> id;
  final Value<int> originId;
  final Value<int> seq;
  final Value<int> sourceJournalId;
  final Value<String> projection;
  final Value<String> kind;
  final Value<String?> action;
  final Value<String> stage;
  final Value<String> error;
  final Value<int> failedAt;
  final Value<int> attempts;
  const JournalDeadLettersCompanion({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    this.sourceJournalId = const Value.absent(),
    this.projection = const Value.absent(),
    this.kind = const Value.absent(),
    this.action = const Value.absent(),
    this.stage = const Value.absent(),
    this.error = const Value.absent(),
    this.failedAt = const Value.absent(),
    this.attempts = const Value.absent(),
  });
  JournalDeadLettersCompanion.insert({
    this.id = const Value.absent(),
    required int originId,
    required int seq,
    required int sourceJournalId,
    required String projection,
    this.kind = const Value.absent(),
    this.action = const Value.absent(),
    required String stage,
    required String error,
    required int failedAt,
    this.attempts = const Value.absent(),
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
    Expression<String>? kind,
    Expression<String>? action,
    Expression<String>? stage,
    Expression<String>? error,
    Expression<int>? failedAt,
    Expression<int>? attempts,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originId != null) 'origin_id': originId,
      if (seq != null) 'seq': seq,
      if (sourceJournalId != null) 'source_journal_id': sourceJournalId,
      if (projection != null) 'projection': projection,
      if (kind != null) 'kind': kind,
      if (action != null) 'action': action,
      if (stage != null) 'stage': stage,
      if (error != null) 'error': error,
      if (failedAt != null) 'failed_at': failedAt,
      if (attempts != null) 'attempts': attempts,
    });
  }

  JournalDeadLettersCompanion copyWith({
    Value<int>? id,
    Value<int>? originId,
    Value<int>? seq,
    Value<int>? sourceJournalId,
    Value<String>? projection,
    Value<String>? kind,
    Value<String?>? action,
    Value<String>? stage,
    Value<String>? error,
    Value<int>? failedAt,
    Value<int>? attempts,
  }) {
    return JournalDeadLettersCompanion(
      id: id ?? this.id,
      originId: originId ?? this.originId,
      seq: seq ?? this.seq,
      sourceJournalId: sourceJournalId ?? this.sourceJournalId,
      projection: projection ?? this.projection,
      kind: kind ?? this.kind,
      action: action ?? this.action,
      stage: stage ?? this.stage,
      error: error ?? this.error,
      failedAt: failedAt ?? this.failedAt,
      attempts: attempts ?? this.attempts,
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
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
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
          ..write('kind: $kind, ')
          ..write('action: $action, ')
          ..write('stage: $stage, ')
          ..write('error: $error, ')
          ..write('failedAt: $failedAt, ')
          ..write('attempts: $attempts')
          ..write(')'))
        .toString();
  }
}

class $JournalImportConflictsTable extends JournalImportConflicts
    with TableInfo<$JournalImportConflictsTable, JournalImportConflict> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalImportConflictsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _existingJournalIdMeta = const VerificationMeta(
    'existingJournalId',
  );
  @override
  late final GeneratedColumn<int> existingJournalId = GeneratedColumn<int>(
    'existing_journal_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _existingBodyMeta = const VerificationMeta(
    'existingBody',
  );
  @override
  late final GeneratedColumn<String> existingBody = GeneratedColumn<String>(
    'existing_body',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _existingTypeMeta = const VerificationMeta(
    'existingType',
  );
  @override
  late final GeneratedColumn<int> existingType = GeneratedColumn<int>(
    'existing_type',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _existingTimeMeta = const VerificationMeta(
    'existingTime',
  );
  @override
  late final GeneratedColumn<int> existingTime = GeneratedColumn<int>(
    'existing_time',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _existingFlagsMeta = const VerificationMeta(
    'existingFlags',
  );
  @override
  late final GeneratedColumn<int> existingFlags = GeneratedColumn<int>(
    'existing_flags',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _existingSourceIdMeta = const VerificationMeta(
    'existingSourceId',
  );
  @override
  late final GeneratedColumn<int> existingSourceId = GeneratedColumn<int>(
    'existing_source_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _candidateSourceIdMeta = const VerificationMeta(
    'candidateSourceId',
  );
  @override
  late final GeneratedColumn<int> candidateSourceId = GeneratedColumn<int>(
    'candidate_source_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateTimeMeta = const VerificationMeta(
    'candidateTime',
  );
  @override
  late final GeneratedColumn<int> candidateTime = GeneratedColumn<int>(
    'candidate_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateFlagsMeta = const VerificationMeta(
    'candidateFlags',
  );
  @override
  late final GeneratedColumn<int> candidateFlags = GeneratedColumn<int>(
    'candidate_flags',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateTypeMeta = const VerificationMeta(
    'candidateType',
  );
  @override
  late final GeneratedColumn<int> candidateType = GeneratedColumn<int>(
    'candidate_type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateBodyMeta = const VerificationMeta(
    'candidateBody',
  );
  @override
  late final GeneratedColumn<String> candidateBody = GeneratedColumn<String>(
    'candidate_body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateHashMeta = const VerificationMeta(
    'candidateHash',
  );
  @override
  late final GeneratedColumn<String> candidateHash = GeneratedColumn<String>(
    'candidate_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolutionMeta = const VerificationMeta(
    'resolution',
  );
  @override
  late final GeneratedColumn<String> resolution = GeneratedColumn<String>(
    'resolution',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
    existingJournalId,
    existingBody,
    existingType,
    existingTime,
    existingFlags,
    existingSourceId,
    candidateSourceId,
    candidateTime,
    candidateFlags,
    candidateType,
    candidateBody,
    candidateHash,
    createdAt,
    resolution,
    resolvedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_import_conflicts';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalImportConflict> instance, {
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
    if (data.containsKey('existing_journal_id')) {
      context.handle(
        _existingJournalIdMeta,
        existingJournalId.isAcceptableOrUnknown(
          data['existing_journal_id']!,
          _existingJournalIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_existingJournalIdMeta);
    }
    if (data.containsKey('existing_body')) {
      context.handle(
        _existingBodyMeta,
        existingBody.isAcceptableOrUnknown(
          data['existing_body']!,
          _existingBodyMeta,
        ),
      );
    }
    if (data.containsKey('existing_type')) {
      context.handle(
        _existingTypeMeta,
        existingType.isAcceptableOrUnknown(
          data['existing_type']!,
          _existingTypeMeta,
        ),
      );
    }
    if (data.containsKey('existing_time')) {
      context.handle(
        _existingTimeMeta,
        existingTime.isAcceptableOrUnknown(
          data['existing_time']!,
          _existingTimeMeta,
        ),
      );
    }
    if (data.containsKey('existing_flags')) {
      context.handle(
        _existingFlagsMeta,
        existingFlags.isAcceptableOrUnknown(
          data['existing_flags']!,
          _existingFlagsMeta,
        ),
      );
    }
    if (data.containsKey('existing_source_id')) {
      context.handle(
        _existingSourceIdMeta,
        existingSourceId.isAcceptableOrUnknown(
          data['existing_source_id']!,
          _existingSourceIdMeta,
        ),
      );
    }
    if (data.containsKey('candidate_source_id')) {
      context.handle(
        _candidateSourceIdMeta,
        candidateSourceId.isAcceptableOrUnknown(
          data['candidate_source_id']!,
          _candidateSourceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateSourceIdMeta);
    }
    if (data.containsKey('candidate_time')) {
      context.handle(
        _candidateTimeMeta,
        candidateTime.isAcceptableOrUnknown(
          data['candidate_time']!,
          _candidateTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateTimeMeta);
    }
    if (data.containsKey('candidate_flags')) {
      context.handle(
        _candidateFlagsMeta,
        candidateFlags.isAcceptableOrUnknown(
          data['candidate_flags']!,
          _candidateFlagsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateFlagsMeta);
    }
    if (data.containsKey('candidate_type')) {
      context.handle(
        _candidateTypeMeta,
        candidateType.isAcceptableOrUnknown(
          data['candidate_type']!,
          _candidateTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateTypeMeta);
    }
    if (data.containsKey('candidate_body')) {
      context.handle(
        _candidateBodyMeta,
        candidateBody.isAcceptableOrUnknown(
          data['candidate_body']!,
          _candidateBodyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateBodyMeta);
    }
    if (data.containsKey('candidate_hash')) {
      context.handle(
        _candidateHashMeta,
        candidateHash.isAcceptableOrUnknown(
          data['candidate_hash']!,
          _candidateHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateHashMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('resolution')) {
      context.handle(
        _resolutionMeta,
        resolution.isAcceptableOrUnknown(data['resolution']!, _resolutionMeta),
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
  JournalImportConflict map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalImportConflict(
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
      existingJournalId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}existing_journal_id'],
      )!,
      existingBody: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}existing_body'],
      ),
      existingType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}existing_type'],
      ),
      existingTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}existing_time'],
      ),
      existingFlags: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}existing_flags'],
      ),
      existingSourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}existing_source_id'],
      ),
      candidateSourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}candidate_source_id'],
      )!,
      candidateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}candidate_time'],
      )!,
      candidateFlags: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}candidate_flags'],
      )!,
      candidateType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}candidate_type'],
      )!,
      candidateBody: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_body'],
      )!,
      candidateHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_hash'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      resolution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolution'],
      ),
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resolved_at'],
      ),
    );
  }

  @override
  $JournalImportConflictsTable createAlias(String alias) {
    return $JournalImportConflictsTable(attachedDatabase, alias);
  }
}

class JournalImportConflict extends DataClass
    implements Insertable<JournalImportConflict> {
  final int id;
  final int originId;
  final int seq;
  final int existingJournalId;
  final String? existingBody;
  final int? existingType;
  final int? existingTime;
  final int? existingFlags;
  final int? existingSourceId;
  final int candidateSourceId;
  final int candidateTime;
  final int candidateFlags;
  final int candidateType;
  final String candidateBody;
  final String candidateHash;
  final int createdAt;
  final String? resolution;
  final int? resolvedAt;
  const JournalImportConflict({
    required this.id,
    required this.originId,
    required this.seq,
    required this.existingJournalId,
    this.existingBody,
    this.existingType,
    this.existingTime,
    this.existingFlags,
    this.existingSourceId,
    required this.candidateSourceId,
    required this.candidateTime,
    required this.candidateFlags,
    required this.candidateType,
    required this.candidateBody,
    required this.candidateHash,
    required this.createdAt,
    this.resolution,
    this.resolvedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['origin_id'] = Variable<int>(originId);
    map['seq'] = Variable<int>(seq);
    map['existing_journal_id'] = Variable<int>(existingJournalId);
    if (!nullToAbsent || existingBody != null) {
      map['existing_body'] = Variable<String>(existingBody);
    }
    if (!nullToAbsent || existingType != null) {
      map['existing_type'] = Variable<int>(existingType);
    }
    if (!nullToAbsent || existingTime != null) {
      map['existing_time'] = Variable<int>(existingTime);
    }
    if (!nullToAbsent || existingFlags != null) {
      map['existing_flags'] = Variable<int>(existingFlags);
    }
    if (!nullToAbsent || existingSourceId != null) {
      map['existing_source_id'] = Variable<int>(existingSourceId);
    }
    map['candidate_source_id'] = Variable<int>(candidateSourceId);
    map['candidate_time'] = Variable<int>(candidateTime);
    map['candidate_flags'] = Variable<int>(candidateFlags);
    map['candidate_type'] = Variable<int>(candidateType);
    map['candidate_body'] = Variable<String>(candidateBody);
    map['candidate_hash'] = Variable<String>(candidateHash);
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || resolution != null) {
      map['resolution'] = Variable<String>(resolution);
    }
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<int>(resolvedAt);
    }
    return map;
  }

  JournalImportConflictsCompanion toCompanion(bool nullToAbsent) {
    return JournalImportConflictsCompanion(
      id: Value(id),
      originId: Value(originId),
      seq: Value(seq),
      existingJournalId: Value(existingJournalId),
      existingBody: existingBody == null && nullToAbsent
          ? const Value.absent()
          : Value(existingBody),
      existingType: existingType == null && nullToAbsent
          ? const Value.absent()
          : Value(existingType),
      existingTime: existingTime == null && nullToAbsent
          ? const Value.absent()
          : Value(existingTime),
      existingFlags: existingFlags == null && nullToAbsent
          ? const Value.absent()
          : Value(existingFlags),
      existingSourceId: existingSourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(existingSourceId),
      candidateSourceId: Value(candidateSourceId),
      candidateTime: Value(candidateTime),
      candidateFlags: Value(candidateFlags),
      candidateType: Value(candidateType),
      candidateBody: Value(candidateBody),
      candidateHash: Value(candidateHash),
      createdAt: Value(createdAt),
      resolution: resolution == null && nullToAbsent
          ? const Value.absent()
          : Value(resolution),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
    );
  }

  factory JournalImportConflict.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalImportConflict(
      id: serializer.fromJson<int>(json['id']),
      originId: serializer.fromJson<int>(json['originId']),
      seq: serializer.fromJson<int>(json['seq']),
      existingJournalId: serializer.fromJson<int>(json['existingJournalId']),
      existingBody: serializer.fromJson<String?>(json['existingBody']),
      existingType: serializer.fromJson<int?>(json['existingType']),
      existingTime: serializer.fromJson<int?>(json['existingTime']),
      existingFlags: serializer.fromJson<int?>(json['existingFlags']),
      existingSourceId: serializer.fromJson<int?>(json['existingSourceId']),
      candidateSourceId: serializer.fromJson<int>(json['candidateSourceId']),
      candidateTime: serializer.fromJson<int>(json['candidateTime']),
      candidateFlags: serializer.fromJson<int>(json['candidateFlags']),
      candidateType: serializer.fromJson<int>(json['candidateType']),
      candidateBody: serializer.fromJson<String>(json['candidateBody']),
      candidateHash: serializer.fromJson<String>(json['candidateHash']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      resolution: serializer.fromJson<String?>(json['resolution']),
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
      'existingJournalId': serializer.toJson<int>(existingJournalId),
      'existingBody': serializer.toJson<String?>(existingBody),
      'existingType': serializer.toJson<int?>(existingType),
      'existingTime': serializer.toJson<int?>(existingTime),
      'existingFlags': serializer.toJson<int?>(existingFlags),
      'existingSourceId': serializer.toJson<int?>(existingSourceId),
      'candidateSourceId': serializer.toJson<int>(candidateSourceId),
      'candidateTime': serializer.toJson<int>(candidateTime),
      'candidateFlags': serializer.toJson<int>(candidateFlags),
      'candidateType': serializer.toJson<int>(candidateType),
      'candidateBody': serializer.toJson<String>(candidateBody),
      'candidateHash': serializer.toJson<String>(candidateHash),
      'createdAt': serializer.toJson<int>(createdAt),
      'resolution': serializer.toJson<String?>(resolution),
      'resolvedAt': serializer.toJson<int?>(resolvedAt),
    };
  }

  JournalImportConflict copyWith({
    int? id,
    int? originId,
    int? seq,
    int? existingJournalId,
    Value<String?> existingBody = const Value.absent(),
    Value<int?> existingType = const Value.absent(),
    Value<int?> existingTime = const Value.absent(),
    Value<int?> existingFlags = const Value.absent(),
    Value<int?> existingSourceId = const Value.absent(),
    int? candidateSourceId,
    int? candidateTime,
    int? candidateFlags,
    int? candidateType,
    String? candidateBody,
    String? candidateHash,
    int? createdAt,
    Value<String?> resolution = const Value.absent(),
    Value<int?> resolvedAt = const Value.absent(),
  }) => JournalImportConflict(
    id: id ?? this.id,
    originId: originId ?? this.originId,
    seq: seq ?? this.seq,
    existingJournalId: existingJournalId ?? this.existingJournalId,
    existingBody: existingBody.present ? existingBody.value : this.existingBody,
    existingType: existingType.present ? existingType.value : this.existingType,
    existingTime: existingTime.present ? existingTime.value : this.existingTime,
    existingFlags: existingFlags.present
        ? existingFlags.value
        : this.existingFlags,
    existingSourceId: existingSourceId.present
        ? existingSourceId.value
        : this.existingSourceId,
    candidateSourceId: candidateSourceId ?? this.candidateSourceId,
    candidateTime: candidateTime ?? this.candidateTime,
    candidateFlags: candidateFlags ?? this.candidateFlags,
    candidateType: candidateType ?? this.candidateType,
    candidateBody: candidateBody ?? this.candidateBody,
    candidateHash: candidateHash ?? this.candidateHash,
    createdAt: createdAt ?? this.createdAt,
    resolution: resolution.present ? resolution.value : this.resolution,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
  );
  JournalImportConflict copyWithCompanion(
    JournalImportConflictsCompanion data,
  ) {
    return JournalImportConflict(
      id: data.id.present ? data.id.value : this.id,
      originId: data.originId.present ? data.originId.value : this.originId,
      seq: data.seq.present ? data.seq.value : this.seq,
      existingJournalId: data.existingJournalId.present
          ? data.existingJournalId.value
          : this.existingJournalId,
      existingBody: data.existingBody.present
          ? data.existingBody.value
          : this.existingBody,
      existingType: data.existingType.present
          ? data.existingType.value
          : this.existingType,
      existingTime: data.existingTime.present
          ? data.existingTime.value
          : this.existingTime,
      existingFlags: data.existingFlags.present
          ? data.existingFlags.value
          : this.existingFlags,
      existingSourceId: data.existingSourceId.present
          ? data.existingSourceId.value
          : this.existingSourceId,
      candidateSourceId: data.candidateSourceId.present
          ? data.candidateSourceId.value
          : this.candidateSourceId,
      candidateTime: data.candidateTime.present
          ? data.candidateTime.value
          : this.candidateTime,
      candidateFlags: data.candidateFlags.present
          ? data.candidateFlags.value
          : this.candidateFlags,
      candidateType: data.candidateType.present
          ? data.candidateType.value
          : this.candidateType,
      candidateBody: data.candidateBody.present
          ? data.candidateBody.value
          : this.candidateBody,
      candidateHash: data.candidateHash.present
          ? data.candidateHash.value
          : this.candidateHash,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      resolution: data.resolution.present
          ? data.resolution.value
          : this.resolution,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalImportConflict(')
          ..write('id: $id, ')
          ..write('originId: $originId, ')
          ..write('seq: $seq, ')
          ..write('existingJournalId: $existingJournalId, ')
          ..write('existingBody: $existingBody, ')
          ..write('existingType: $existingType, ')
          ..write('existingTime: $existingTime, ')
          ..write('existingFlags: $existingFlags, ')
          ..write('existingSourceId: $existingSourceId, ')
          ..write('candidateSourceId: $candidateSourceId, ')
          ..write('candidateTime: $candidateTime, ')
          ..write('candidateFlags: $candidateFlags, ')
          ..write('candidateType: $candidateType, ')
          ..write('candidateBody: $candidateBody, ')
          ..write('candidateHash: $candidateHash, ')
          ..write('createdAt: $createdAt, ')
          ..write('resolution: $resolution, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    originId,
    seq,
    existingJournalId,
    existingBody,
    existingType,
    existingTime,
    existingFlags,
    existingSourceId,
    candidateSourceId,
    candidateTime,
    candidateFlags,
    candidateType,
    candidateBody,
    candidateHash,
    createdAt,
    resolution,
    resolvedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalImportConflict &&
          other.id == this.id &&
          other.originId == this.originId &&
          other.seq == this.seq &&
          other.existingJournalId == this.existingJournalId &&
          other.existingBody == this.existingBody &&
          other.existingType == this.existingType &&
          other.existingTime == this.existingTime &&
          other.existingFlags == this.existingFlags &&
          other.existingSourceId == this.existingSourceId &&
          other.candidateSourceId == this.candidateSourceId &&
          other.candidateTime == this.candidateTime &&
          other.candidateFlags == this.candidateFlags &&
          other.candidateType == this.candidateType &&
          other.candidateBody == this.candidateBody &&
          other.candidateHash == this.candidateHash &&
          other.createdAt == this.createdAt &&
          other.resolution == this.resolution &&
          other.resolvedAt == this.resolvedAt);
}

class JournalImportConflictsCompanion
    extends UpdateCompanion<JournalImportConflict> {
  final Value<int> id;
  final Value<int> originId;
  final Value<int> seq;
  final Value<int> existingJournalId;
  final Value<String?> existingBody;
  final Value<int?> existingType;
  final Value<int?> existingTime;
  final Value<int?> existingFlags;
  final Value<int?> existingSourceId;
  final Value<int> candidateSourceId;
  final Value<int> candidateTime;
  final Value<int> candidateFlags;
  final Value<int> candidateType;
  final Value<String> candidateBody;
  final Value<String> candidateHash;
  final Value<int> createdAt;
  final Value<String?> resolution;
  final Value<int?> resolvedAt;
  const JournalImportConflictsCompanion({
    this.id = const Value.absent(),
    this.originId = const Value.absent(),
    this.seq = const Value.absent(),
    this.existingJournalId = const Value.absent(),
    this.existingBody = const Value.absent(),
    this.existingType = const Value.absent(),
    this.existingTime = const Value.absent(),
    this.existingFlags = const Value.absent(),
    this.existingSourceId = const Value.absent(),
    this.candidateSourceId = const Value.absent(),
    this.candidateTime = const Value.absent(),
    this.candidateFlags = const Value.absent(),
    this.candidateType = const Value.absent(),
    this.candidateBody = const Value.absent(),
    this.candidateHash = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.resolution = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  });
  JournalImportConflictsCompanion.insert({
    this.id = const Value.absent(),
    required int originId,
    required int seq,
    required int existingJournalId,
    this.existingBody = const Value.absent(),
    this.existingType = const Value.absent(),
    this.existingTime = const Value.absent(),
    this.existingFlags = const Value.absent(),
    this.existingSourceId = const Value.absent(),
    required int candidateSourceId,
    required int candidateTime,
    required int candidateFlags,
    required int candidateType,
    required String candidateBody,
    required String candidateHash,
    required int createdAt,
    this.resolution = const Value.absent(),
    this.resolvedAt = const Value.absent(),
  }) : originId = Value(originId),
       seq = Value(seq),
       existingJournalId = Value(existingJournalId),
       candidateSourceId = Value(candidateSourceId),
       candidateTime = Value(candidateTime),
       candidateFlags = Value(candidateFlags),
       candidateType = Value(candidateType),
       candidateBody = Value(candidateBody),
       candidateHash = Value(candidateHash),
       createdAt = Value(createdAt);
  static Insertable<JournalImportConflict> custom({
    Expression<int>? id,
    Expression<int>? originId,
    Expression<int>? seq,
    Expression<int>? existingJournalId,
    Expression<String>? existingBody,
    Expression<int>? existingType,
    Expression<int>? existingTime,
    Expression<int>? existingFlags,
    Expression<int>? existingSourceId,
    Expression<int>? candidateSourceId,
    Expression<int>? candidateTime,
    Expression<int>? candidateFlags,
    Expression<int>? candidateType,
    Expression<String>? candidateBody,
    Expression<String>? candidateHash,
    Expression<int>? createdAt,
    Expression<String>? resolution,
    Expression<int>? resolvedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originId != null) 'origin_id': originId,
      if (seq != null) 'seq': seq,
      if (existingJournalId != null) 'existing_journal_id': existingJournalId,
      if (existingBody != null) 'existing_body': existingBody,
      if (existingType != null) 'existing_type': existingType,
      if (existingTime != null) 'existing_time': existingTime,
      if (existingFlags != null) 'existing_flags': existingFlags,
      if (existingSourceId != null) 'existing_source_id': existingSourceId,
      if (candidateSourceId != null) 'candidate_source_id': candidateSourceId,
      if (candidateTime != null) 'candidate_time': candidateTime,
      if (candidateFlags != null) 'candidate_flags': candidateFlags,
      if (candidateType != null) 'candidate_type': candidateType,
      if (candidateBody != null) 'candidate_body': candidateBody,
      if (candidateHash != null) 'candidate_hash': candidateHash,
      if (createdAt != null) 'created_at': createdAt,
      if (resolution != null) 'resolution': resolution,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
    });
  }

  JournalImportConflictsCompanion copyWith({
    Value<int>? id,
    Value<int>? originId,
    Value<int>? seq,
    Value<int>? existingJournalId,
    Value<String?>? existingBody,
    Value<int?>? existingType,
    Value<int?>? existingTime,
    Value<int?>? existingFlags,
    Value<int?>? existingSourceId,
    Value<int>? candidateSourceId,
    Value<int>? candidateTime,
    Value<int>? candidateFlags,
    Value<int>? candidateType,
    Value<String>? candidateBody,
    Value<String>? candidateHash,
    Value<int>? createdAt,
    Value<String?>? resolution,
    Value<int?>? resolvedAt,
  }) {
    return JournalImportConflictsCompanion(
      id: id ?? this.id,
      originId: originId ?? this.originId,
      seq: seq ?? this.seq,
      existingJournalId: existingJournalId ?? this.existingJournalId,
      existingBody: existingBody ?? this.existingBody,
      existingType: existingType ?? this.existingType,
      existingTime: existingTime ?? this.existingTime,
      existingFlags: existingFlags ?? this.existingFlags,
      existingSourceId: existingSourceId ?? this.existingSourceId,
      candidateSourceId: candidateSourceId ?? this.candidateSourceId,
      candidateTime: candidateTime ?? this.candidateTime,
      candidateFlags: candidateFlags ?? this.candidateFlags,
      candidateType: candidateType ?? this.candidateType,
      candidateBody: candidateBody ?? this.candidateBody,
      candidateHash: candidateHash ?? this.candidateHash,
      createdAt: createdAt ?? this.createdAt,
      resolution: resolution ?? this.resolution,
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
    if (existingJournalId.present) {
      map['existing_journal_id'] = Variable<int>(existingJournalId.value);
    }
    if (existingBody.present) {
      map['existing_body'] = Variable<String>(existingBody.value);
    }
    if (existingType.present) {
      map['existing_type'] = Variable<int>(existingType.value);
    }
    if (existingTime.present) {
      map['existing_time'] = Variable<int>(existingTime.value);
    }
    if (existingFlags.present) {
      map['existing_flags'] = Variable<int>(existingFlags.value);
    }
    if (existingSourceId.present) {
      map['existing_source_id'] = Variable<int>(existingSourceId.value);
    }
    if (candidateSourceId.present) {
      map['candidate_source_id'] = Variable<int>(candidateSourceId.value);
    }
    if (candidateTime.present) {
      map['candidate_time'] = Variable<int>(candidateTime.value);
    }
    if (candidateFlags.present) {
      map['candidate_flags'] = Variable<int>(candidateFlags.value);
    }
    if (candidateType.present) {
      map['candidate_type'] = Variable<int>(candidateType.value);
    }
    if (candidateBody.present) {
      map['candidate_body'] = Variable<String>(candidateBody.value);
    }
    if (candidateHash.present) {
      map['candidate_hash'] = Variable<String>(candidateHash.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (resolution.present) {
      map['resolution'] = Variable<String>(resolution.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<int>(resolvedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalImportConflictsCompanion(')
          ..write('id: $id, ')
          ..write('originId: $originId, ')
          ..write('seq: $seq, ')
          ..write('existingJournalId: $existingJournalId, ')
          ..write('existingBody: $existingBody, ')
          ..write('existingType: $existingType, ')
          ..write('existingTime: $existingTime, ')
          ..write('existingFlags: $existingFlags, ')
          ..write('existingSourceId: $existingSourceId, ')
          ..write('candidateSourceId: $candidateSourceId, ')
          ..write('candidateTime: $candidateTime, ')
          ..write('candidateFlags: $candidateFlags, ')
          ..write('candidateType: $candidateType, ')
          ..write('candidateBody: $candidateBody, ')
          ..write('candidateHash: $candidateHash, ')
          ..write('createdAt: $createdAt, ')
          ..write('resolution: $resolution, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }
}

class $JournalMediaMappingsTable extends JournalMediaMappings
    with TableInfo<$JournalMediaMappingsTable, JournalMediaMapping> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalMediaMappingsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _sourcePathMeta = const VerificationMeta(
    'sourcePath',
  );
  @override
  late final GeneratedColumn<String> sourcePath = GeneratedColumn<String>(
    'source_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [originId, sourcePath, localPath];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_media_mappings';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalMediaMapping> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('origin_id')) {
      context.handle(
        _originIdMeta,
        originId.isAcceptableOrUnknown(data['origin_id']!, _originIdMeta),
      );
    } else if (isInserting) {
      context.missing(_originIdMeta);
    }
    if (data.containsKey('source_path')) {
      context.handle(
        _sourcePathMeta,
        sourcePath.isAcceptableOrUnknown(data['source_path']!, _sourcePathMeta),
      );
    } else if (isInserting) {
      context.missing(_sourcePathMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    } else if (isInserting) {
      context.missing(_localPathMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {originId, sourcePath};
  @override
  JournalMediaMapping map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalMediaMapping(
      originId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_id'],
      )!,
      sourcePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_path'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
    );
  }

  @override
  $JournalMediaMappingsTable createAlias(String alias) {
    return $JournalMediaMappingsTable(attachedDatabase, alias);
  }
}

class JournalMediaMapping extends DataClass
    implements Insertable<JournalMediaMapping> {
  final int originId;
  final String sourcePath;
  final String localPath;
  const JournalMediaMapping({
    required this.originId,
    required this.sourcePath,
    required this.localPath,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['origin_id'] = Variable<int>(originId);
    map['source_path'] = Variable<String>(sourcePath);
    map['local_path'] = Variable<String>(localPath);
    return map;
  }

  JournalMediaMappingsCompanion toCompanion(bool nullToAbsent) {
    return JournalMediaMappingsCompanion(
      originId: Value(originId),
      sourcePath: Value(sourcePath),
      localPath: Value(localPath),
    );
  }

  factory JournalMediaMapping.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalMediaMapping(
      originId: serializer.fromJson<int>(json['originId']),
      sourcePath: serializer.fromJson<String>(json['sourcePath']),
      localPath: serializer.fromJson<String>(json['localPath']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'originId': serializer.toJson<int>(originId),
      'sourcePath': serializer.toJson<String>(sourcePath),
      'localPath': serializer.toJson<String>(localPath),
    };
  }

  JournalMediaMapping copyWith({
    int? originId,
    String? sourcePath,
    String? localPath,
  }) => JournalMediaMapping(
    originId: originId ?? this.originId,
    sourcePath: sourcePath ?? this.sourcePath,
    localPath: localPath ?? this.localPath,
  );
  JournalMediaMapping copyWithCompanion(JournalMediaMappingsCompanion data) {
    return JournalMediaMapping(
      originId: data.originId.present ? data.originId.value : this.originId,
      sourcePath: data.sourcePath.present
          ? data.sourcePath.value
          : this.sourcePath,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalMediaMapping(')
          ..write('originId: $originId, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('localPath: $localPath')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(originId, sourcePath, localPath);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalMediaMapping &&
          other.originId == this.originId &&
          other.sourcePath == this.sourcePath &&
          other.localPath == this.localPath);
}

class JournalMediaMappingsCompanion
    extends UpdateCompanion<JournalMediaMapping> {
  final Value<int> originId;
  final Value<String> sourcePath;
  final Value<String> localPath;
  final Value<int> rowid;
  const JournalMediaMappingsCompanion({
    this.originId = const Value.absent(),
    this.sourcePath = const Value.absent(),
    this.localPath = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JournalMediaMappingsCompanion.insert({
    required int originId,
    required String sourcePath,
    required String localPath,
    this.rowid = const Value.absent(),
  }) : originId = Value(originId),
       sourcePath = Value(sourcePath),
       localPath = Value(localPath);
  static Insertable<JournalMediaMapping> custom({
    Expression<int>? originId,
    Expression<String>? sourcePath,
    Expression<String>? localPath,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (originId != null) 'origin_id': originId,
      if (sourcePath != null) 'source_path': sourcePath,
      if (localPath != null) 'local_path': localPath,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JournalMediaMappingsCompanion copyWith({
    Value<int>? originId,
    Value<String>? sourcePath,
    Value<String>? localPath,
    Value<int>? rowid,
  }) {
    return JournalMediaMappingsCompanion(
      originId: originId ?? this.originId,
      sourcePath: sourcePath ?? this.sourcePath,
      localPath: localPath ?? this.localPath,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (originId.present) {
      map['origin_id'] = Variable<int>(originId.value);
    }
    if (sourcePath.present) {
      map['source_path'] = Variable<String>(sourcePath.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalMediaMappingsCompanion(')
          ..write('originId: $originId, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('localPath: $localPath, ')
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
  late final $JournalImportConflictsTable journalImportConflicts =
      $JournalImportConflictsTable(this);
  late final $JournalMediaMappingsTable journalMediaMappings =
      $JournalMediaMappingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    journal,
    journalOrigins,
    journalDeadLetters,
    journalImportConflicts,
    journalMediaMappings,
  ];
}

typedef $$JournalTableCreateCompanionBuilder =
    JournalCompanion Function({
      Value<int> id,
      Value<int> originId,
      Value<int> seq,
      Value<int?> sourceId,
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
      Value<int?> sourceId,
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

  ColumnFilters<int> get sourceId => $composableBuilder(
    column: $table.sourceId,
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

  ColumnOrderings<int> get sourceId => $composableBuilder(
    column: $table.sourceId,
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

  GeneratedColumn<int> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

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
                Value<int?> sourceId = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<int> flags = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String> body = const Value.absent(),
              }) => JournalCompanion(
                id: id,
                originId: originId,
                seq: seq,
                sourceId: sourceId,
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
                Value<int?> sourceId = const Value.absent(),
                required int time,
                Value<int> flags = const Value.absent(),
                required int type,
                required String body,
              }) => JournalCompanion.insert(
                id: id,
                originId: originId,
                seq: seq,
                sourceId: sourceId,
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
      Value<String> kind,
      Value<String?> action,
      required String stage,
      required String error,
      required int failedAt,
      Value<int> attempts,
    });
typedef $$JournalDeadLettersTableUpdateCompanionBuilder =
    JournalDeadLettersCompanion Function({
      Value<int> id,
      Value<int> originId,
      Value<int> seq,
      Value<int> sourceJournalId,
      Value<String> projection,
      Value<String> kind,
      Value<String?> action,
      Value<String> stage,
      Value<String> error,
      Value<int> failedAt,
      Value<int> attempts,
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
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

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get stage =>
      $composableBuilder(column: $table.stage, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get failedAt =>
      $composableBuilder(column: $table.failedAt, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);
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
                Value<String> kind = const Value.absent(),
                Value<String?> action = const Value.absent(),
                Value<String> stage = const Value.absent(),
                Value<String> error = const Value.absent(),
                Value<int> failedAt = const Value.absent(),
                Value<int> attempts = const Value.absent(),
              }) => JournalDeadLettersCompanion(
                id: id,
                originId: originId,
                seq: seq,
                sourceJournalId: sourceJournalId,
                projection: projection,
                kind: kind,
                action: action,
                stage: stage,
                error: error,
                failedAt: failedAt,
                attempts: attempts,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int originId,
                required int seq,
                required int sourceJournalId,
                required String projection,
                Value<String> kind = const Value.absent(),
                Value<String?> action = const Value.absent(),
                required String stage,
                required String error,
                required int failedAt,
                Value<int> attempts = const Value.absent(),
              }) => JournalDeadLettersCompanion.insert(
                id: id,
                originId: originId,
                seq: seq,
                sourceJournalId: sourceJournalId,
                projection: projection,
                kind: kind,
                action: action,
                stage: stage,
                error: error,
                failedAt: failedAt,
                attempts: attempts,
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
typedef $$JournalImportConflictsTableCreateCompanionBuilder =
    JournalImportConflictsCompanion Function({
      Value<int> id,
      required int originId,
      required int seq,
      required int existingJournalId,
      Value<String?> existingBody,
      Value<int?> existingType,
      Value<int?> existingTime,
      Value<int?> existingFlags,
      Value<int?> existingSourceId,
      required int candidateSourceId,
      required int candidateTime,
      required int candidateFlags,
      required int candidateType,
      required String candidateBody,
      required String candidateHash,
      required int createdAt,
      Value<String?> resolution,
      Value<int?> resolvedAt,
    });
typedef $$JournalImportConflictsTableUpdateCompanionBuilder =
    JournalImportConflictsCompanion Function({
      Value<int> id,
      Value<int> originId,
      Value<int> seq,
      Value<int> existingJournalId,
      Value<String?> existingBody,
      Value<int?> existingType,
      Value<int?> existingTime,
      Value<int?> existingFlags,
      Value<int?> existingSourceId,
      Value<int> candidateSourceId,
      Value<int> candidateTime,
      Value<int> candidateFlags,
      Value<int> candidateType,
      Value<String> candidateBody,
      Value<String> candidateHash,
      Value<int> createdAt,
      Value<String?> resolution,
      Value<int?> resolvedAt,
    });

class $$JournalImportConflictsTableFilterComposer
    extends Composer<_$AppDb, $JournalImportConflictsTable> {
  $$JournalImportConflictsTableFilterComposer({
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

  ColumnFilters<int> get existingJournalId => $composableBuilder(
    column: $table.existingJournalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get existingBody => $composableBuilder(
    column: $table.existingBody,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get existingType => $composableBuilder(
    column: $table.existingType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get existingTime => $composableBuilder(
    column: $table.existingTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get existingFlags => $composableBuilder(
    column: $table.existingFlags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get existingSourceId => $composableBuilder(
    column: $table.existingSourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get candidateSourceId => $composableBuilder(
    column: $table.candidateSourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get candidateTime => $composableBuilder(
    column: $table.candidateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get candidateFlags => $composableBuilder(
    column: $table.candidateFlags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get candidateType => $composableBuilder(
    column: $table.candidateType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidateBody => $composableBuilder(
    column: $table.candidateBody,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidateHash => $composableBuilder(
    column: $table.candidateHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalImportConflictsTableOrderingComposer
    extends Composer<_$AppDb, $JournalImportConflictsTable> {
  $$JournalImportConflictsTableOrderingComposer({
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

  ColumnOrderings<int> get existingJournalId => $composableBuilder(
    column: $table.existingJournalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get existingBody => $composableBuilder(
    column: $table.existingBody,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get existingType => $composableBuilder(
    column: $table.existingType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get existingTime => $composableBuilder(
    column: $table.existingTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get existingFlags => $composableBuilder(
    column: $table.existingFlags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get existingSourceId => $composableBuilder(
    column: $table.existingSourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get candidateSourceId => $composableBuilder(
    column: $table.candidateSourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get candidateTime => $composableBuilder(
    column: $table.candidateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get candidateFlags => $composableBuilder(
    column: $table.candidateFlags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get candidateType => $composableBuilder(
    column: $table.candidateType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidateBody => $composableBuilder(
    column: $table.candidateBody,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidateHash => $composableBuilder(
    column: $table.candidateHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalImportConflictsTableAnnotationComposer
    extends Composer<_$AppDb, $JournalImportConflictsTable> {
  $$JournalImportConflictsTableAnnotationComposer({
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

  GeneratedColumn<int> get existingJournalId => $composableBuilder(
    column: $table.existingJournalId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get existingBody => $composableBuilder(
    column: $table.existingBody,
    builder: (column) => column,
  );

  GeneratedColumn<int> get existingType => $composableBuilder(
    column: $table.existingType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get existingTime => $composableBuilder(
    column: $table.existingTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get existingFlags => $composableBuilder(
    column: $table.existingFlags,
    builder: (column) => column,
  );

  GeneratedColumn<int> get existingSourceId => $composableBuilder(
    column: $table.existingSourceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get candidateSourceId => $composableBuilder(
    column: $table.candidateSourceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get candidateTime => $composableBuilder(
    column: $table.candidateTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get candidateFlags => $composableBuilder(
    column: $table.candidateFlags,
    builder: (column) => column,
  );

  GeneratedColumn<int> get candidateType => $composableBuilder(
    column: $table.candidateType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get candidateBody => $composableBuilder(
    column: $table.candidateBody,
    builder: (column) => column,
  );

  GeneratedColumn<String> get candidateHash => $composableBuilder(
    column: $table.candidateHash,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );
}

class $$JournalImportConflictsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $JournalImportConflictsTable,
          JournalImportConflict,
          $$JournalImportConflictsTableFilterComposer,
          $$JournalImportConflictsTableOrderingComposer,
          $$JournalImportConflictsTableAnnotationComposer,
          $$JournalImportConflictsTableCreateCompanionBuilder,
          $$JournalImportConflictsTableUpdateCompanionBuilder,
          (
            JournalImportConflict,
            BaseReferences<
              _$AppDb,
              $JournalImportConflictsTable,
              JournalImportConflict
            >,
          ),
          JournalImportConflict,
          PrefetchHooks Function()
        > {
  $$JournalImportConflictsTableTableManager(
    _$AppDb db,
    $JournalImportConflictsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalImportConflictsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$JournalImportConflictsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$JournalImportConflictsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> originId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<int> existingJournalId = const Value.absent(),
                Value<String?> existingBody = const Value.absent(),
                Value<int?> existingType = const Value.absent(),
                Value<int?> existingTime = const Value.absent(),
                Value<int?> existingFlags = const Value.absent(),
                Value<int?> existingSourceId = const Value.absent(),
                Value<int> candidateSourceId = const Value.absent(),
                Value<int> candidateTime = const Value.absent(),
                Value<int> candidateFlags = const Value.absent(),
                Value<int> candidateType = const Value.absent(),
                Value<String> candidateBody = const Value.absent(),
                Value<String> candidateHash = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<String?> resolution = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
              }) => JournalImportConflictsCompanion(
                id: id,
                originId: originId,
                seq: seq,
                existingJournalId: existingJournalId,
                existingBody: existingBody,
                existingType: existingType,
                existingTime: existingTime,
                existingFlags: existingFlags,
                existingSourceId: existingSourceId,
                candidateSourceId: candidateSourceId,
                candidateTime: candidateTime,
                candidateFlags: candidateFlags,
                candidateType: candidateType,
                candidateBody: candidateBody,
                candidateHash: candidateHash,
                createdAt: createdAt,
                resolution: resolution,
                resolvedAt: resolvedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int originId,
                required int seq,
                required int existingJournalId,
                Value<String?> existingBody = const Value.absent(),
                Value<int?> existingType = const Value.absent(),
                Value<int?> existingTime = const Value.absent(),
                Value<int?> existingFlags = const Value.absent(),
                Value<int?> existingSourceId = const Value.absent(),
                required int candidateSourceId,
                required int candidateTime,
                required int candidateFlags,
                required int candidateType,
                required String candidateBody,
                required String candidateHash,
                required int createdAt,
                Value<String?> resolution = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
              }) => JournalImportConflictsCompanion.insert(
                id: id,
                originId: originId,
                seq: seq,
                existingJournalId: existingJournalId,
                existingBody: existingBody,
                existingType: existingType,
                existingTime: existingTime,
                existingFlags: existingFlags,
                existingSourceId: existingSourceId,
                candidateSourceId: candidateSourceId,
                candidateTime: candidateTime,
                candidateFlags: candidateFlags,
                candidateType: candidateType,
                candidateBody: candidateBody,
                candidateHash: candidateHash,
                createdAt: createdAt,
                resolution: resolution,
                resolvedAt: resolvedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $JournalImportConflictsTable,
                    JournalImportConflict
                  >(table),
                  BaseReferences<
                    _$AppDb,
                    $JournalImportConflictsTable,
                    JournalImportConflict
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalImportConflictsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $JournalImportConflictsTable,
      JournalImportConflict,
      $$JournalImportConflictsTableFilterComposer,
      $$JournalImportConflictsTableOrderingComposer,
      $$JournalImportConflictsTableAnnotationComposer,
      $$JournalImportConflictsTableCreateCompanionBuilder,
      $$JournalImportConflictsTableUpdateCompanionBuilder,
      (
        JournalImportConflict,
        BaseReferences<
          _$AppDb,
          $JournalImportConflictsTable,
          JournalImportConflict
        >,
      ),
      JournalImportConflict,
      PrefetchHooks Function()
    >;
typedef $$JournalMediaMappingsTableCreateCompanionBuilder =
    JournalMediaMappingsCompanion Function({
      required int originId,
      required String sourcePath,
      required String localPath,
      Value<int> rowid,
    });
typedef $$JournalMediaMappingsTableUpdateCompanionBuilder =
    JournalMediaMappingsCompanion Function({
      Value<int> originId,
      Value<String> sourcePath,
      Value<String> localPath,
      Value<int> rowid,
    });

class $$JournalMediaMappingsTableFilterComposer
    extends Composer<_$AppDb, $JournalMediaMappingsTable> {
  $$JournalMediaMappingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get originId => $composableBuilder(
    column: $table.originId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalMediaMappingsTableOrderingComposer
    extends Composer<_$AppDb, $JournalMediaMappingsTable> {
  $$JournalMediaMappingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get originId => $composableBuilder(
    column: $table.originId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalMediaMappingsTableAnnotationComposer
    extends Composer<_$AppDb, $JournalMediaMappingsTable> {
  $$JournalMediaMappingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get originId =>
      $composableBuilder(column: $table.originId, builder: (column) => column);

  GeneratedColumn<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);
}

class $$JournalMediaMappingsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $JournalMediaMappingsTable,
          JournalMediaMapping,
          $$JournalMediaMappingsTableFilterComposer,
          $$JournalMediaMappingsTableOrderingComposer,
          $$JournalMediaMappingsTableAnnotationComposer,
          $$JournalMediaMappingsTableCreateCompanionBuilder,
          $$JournalMediaMappingsTableUpdateCompanionBuilder,
          (
            JournalMediaMapping,
            BaseReferences<
              _$AppDb,
              $JournalMediaMappingsTable,
              JournalMediaMapping
            >,
          ),
          JournalMediaMapping,
          PrefetchHooks Function()
        > {
  $$JournalMediaMappingsTableTableManager(
    _$AppDb db,
    $JournalMediaMappingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalMediaMappingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalMediaMappingsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$JournalMediaMappingsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> originId = const Value.absent(),
                Value<String> sourcePath = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JournalMediaMappingsCompanion(
                originId: originId,
                sourcePath: sourcePath,
                localPath: localPath,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int originId,
                required String sourcePath,
                required String localPath,
                Value<int> rowid = const Value.absent(),
              }) => JournalMediaMappingsCompanion.insert(
                originId: originId,
                sourcePath: sourcePath,
                localPath: localPath,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JournalMediaMappingsTable, JournalMediaMapping>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDb,
                    $JournalMediaMappingsTable,
                    JournalMediaMapping
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalMediaMappingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $JournalMediaMappingsTable,
      JournalMediaMapping,
      $$JournalMediaMappingsTableFilterComposer,
      $$JournalMediaMappingsTableOrderingComposer,
      $$JournalMediaMappingsTableAnnotationComposer,
      $$JournalMediaMappingsTableCreateCompanionBuilder,
      $$JournalMediaMappingsTableUpdateCompanionBuilder,
      (
        JournalMediaMapping,
        BaseReferences<
          _$AppDb,
          $JournalMediaMappingsTable,
          JournalMediaMapping
        >,
      ),
      JournalMediaMapping,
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
  $$JournalImportConflictsTableTableManager get journalImportConflicts =>
      $$JournalImportConflictsTableTableManager(
        _db,
        _db.journalImportConflicts,
      );
  $$JournalMediaMappingsTableTableManager get journalMediaMappings =>
      $$JournalMediaMappingsTableTableManager(_db, _db.journalMediaMappings);
}

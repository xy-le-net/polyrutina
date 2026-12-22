// Night Watch-themed vocabulary for the nightscribe test-data generator:
// root and branch field names, routine names by archetype, note texts in
// three length tiers by slot, checklist item sets by archetype, Other
// being kinds and names, Moscow place names for geo coordinates, twelve
// plot threads distributed across five archetypes with named beats, and
// minimal valid media payloads (JPEG, WAV, MP4) used when the plan
// attaches synthetic files.
//
// Archetypes: inspection, chase, interrogation, incident, routine. Each
// archetype groups related threads, routine names, and checklist sets so
// that a plan can pick a coherent subset from a thread rather than from
// the whole vocabulary.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Note length tier: short, medium, and long note texts by slot.
enum NoteLength { short, medium, long }

/// Plot archetype: which family of story the thread belongs to. Used to
/// pick routine names and checklist sets that fit the thread.
enum ThreadArchetype { inspection, chase, interrogation, incident, routine }

/// One plot thread: a named chain of beats bound to an Other kind and a
/// preferred routine name. The plan tries `findRoutineByName(routineName)`
/// before activating; the archetype is the stable selector that newer
/// plan code may use instead of the name. Each active thread doubles the
/// weight of its next beat's action kind.
class PlotThread {
  final String name;
  final ThreadArchetype archetype;
  final String routineName;
  final String otherKind;
  final List<String> beats;
  final String summary;

  const PlotThread({
    required this.name,
    required this.archetype,
    required this.routineName,
    required this.otherKind,
    required this.beats,
    required this.summary,
  });
}

/// Static vocabulary and pickers consumed by the plan, the action table,
/// and the export pass. All strings are Russian; the code is English.
class NightscribeVocab {
  const NightscribeVocab._();

  // ---- Field graph ----

  // Root field names. The first is used for the root seeded at plan
  // start; further roots are created by the plan in list order, and
  // when the list is exhausted the name gets a numeric suffix (see
  // NightscribePlan._createFieldNode).
  static const List<String> fieldRoots = [
    'Патруль',
    'Дневной дозор',
    'Тёмный отдел',
    'Ночной дозор',
    'Инквизиция',
    'Канцелярия',
    'Архив',
    'Аналитика',
    'Оперативный отдел',
    'Дежурство',
    'Лицензии',
  ];

  // Branch names, picked by createFieldNode.
  static const List<String> fieldBranches = [
    'Сумрак',
    'Аналитика',
    'Архив',
    'Канцелярия',
    'Оперативный отдел',
    'Иные',
    'Лицензии',
    'Ночная смена',
    'Дневная смена',
    'Дежурство',
  ];

  // ---- Routine names ----

  // Flat pool of routine names, used when no thread archetype applies.
  // Unions the per-archetype lists below; kept as a single list so that
  // pickName(rng, routineNames) keeps working unchanged.
  static const List<String> routineNames = [
    // general
    'Патруль',
    'Выезд по вызову',
    'Идентификация Иного',
    'Проверка лицензии',
    'Закрытие портала',
    'Обход Сумрака',
    'Дежурство у портала',
    'Опрос свидетеля',
    'Осмотр места',
    'Проверка печати',
    // added for archetypes
    'Внеплановая проверка',
    'Ревизия архива',
    'Перехват',
    'Погоня',
    'Задержание',
    'Допрос задержанного',
    'Прорыв Сумрака',
    'Аномалия на объекте',
    'Ночной патруль',
    'Сдача смены',
  ];

  // Routine name pools per archetype; the plan picks the first entry when
  // it needs to create a routine for a thread whose preferred name is
  // absent, but any entry is admissible.
  static const Map<ThreadArchetype, List<String>> routineNamesByArchetype = {
    ThreadArchetype.inspection: [
      'Внеплановая проверка',
      'Ревизия архива',
      'Проверка печати',
      'Проверка лицензии',
    ],
    ThreadArchetype.chase: [
      'Перехват',
      'Погоня',
      'Задержание',
      'Выезд по вызову',
    ],
    ThreadArchetype.interrogation: [
      'Опрос свидетеля',
      'Допрос задержанного',
      'Идентификация Иного',
    ],
    ThreadArchetype.incident: [
      'Прорыв Сумрака',
      'Аномалия на объекте',
      'Закрытие портала',
      'Обход Сумрака',
    ],
    ThreadArchetype.routine: [
      'Ночной патруль',
      'Сдача смены',
      'Патруль',
      'Дежурство у портала',
      'Осмотр места',
    ],
  };

  // ---- Note texts by slot ----

  // Short notes, one sentence, used for text traces in silent phases.
  static const Map<String, List<String>> slotTextsShort = {
    'note': ['Всё тихо', 'Наблюдение', 'Проверено', 'Следов нет'],
    'prep': ['Снаряжение готово', 'Инструктаж проведён', 'Документы на руках'],
    'transit': ['В пути', 'Прибыл на место', 'Пробки на Садовом'],
    'work': ['Осмотр', 'Беседа', 'Проверка', 'Фиксация'],
    'idle': ['Ожидание', 'Тишина', 'Ничего'],
    'closeout': ['Отчёт сдан', 'Смена закрыта', 'Замечаний нет'],
  };

  // Medium notes, two clauses, used for routine activity.
  static const Map<String, List<String>> slotTextsMedium = {
    'note': [
      'Ночь без происшествий, патруль в обычном режиме',
      'Проверены посты на Патриарших и Китай-городе',
      'Смена прошла спокойно, замечаний нет',
    ],
    'prep': [
      'Снаряжение проверено, амулеты заряжены',
      'Инструктаж проведён, документы в порядке',
      'Оружие и лицензия при себе',
    ],
    'transit': [
      'Выехал по вызову, прибытие через полчаса',
      'Пробки на Садовом, задержка небольшая',
      'На месте, приступаю к осмотру',
    ],
    'work': [
      'Проверка лицензии у задержанного Иного',
      'Осмотр портала, замеры фона',
      'Беседа со свидетелем, показания записаны',
    ],
    'idle': [
      'Ожидание следующего вызова',
      'Ночь тихая, наблюдение продолжается',
    ],
    'closeout': ['Отчёт направлен в аналитику', 'Смена закрыта, претензий нет'],
  };

  // Long notes, three clauses, used for reports and closing observations.
  static const Map<String, List<String>> slotTextsLong = {
    'note': [
      'Патруль прошёл по маршруту Патриаршие — Китай-город — Таганка, '
          'замечаний нет; фон в норме, посторонних следов Сумрака не '
          'обнаружено.',
      'Дежурство у портала в Останкино прошло без происшествий; печать '
          'цела, подписи на месте, обход совершён дважды.',
    ],
    'prep': [
      'Снаряжение проверено: амулеты заряжены, документы в порядке, '
          'оружие при себе; инструктаж проведён, задачи распределены.',
    ],
    'transit': [
      'Выехал по вызову из Патриарших в сторону Арбата; пробки на '
          'Садовом, прибытие задерживается на четверть часа.',
    ],
    'work': [
      'Проверка лицензии у задержанного тёмного: печать светлой стороны '
          'на месте, отметка о регистрации действительна, срок не истёк.',
      'Осмотр портала: фон повышен, печать ослаблена, требуется закрытие; '
          'координаты переданы в аналитику.',
    ],
    'idle': [
      'Ожидание следующего вызова; смена идёт по графику, наблюдение '
          'продолжается.',
    ],
    'closeout': [
      'Отчёт направлен в аналитику: закрыт портал в Патриарших, проверены '
          'лицензии у двух Иных, задержан вампир; претензий к смене нет.',
    ],
  };

  // ---- Checklist item sets ----

  // Named checklist kinds, grouped by archetype. The executor picks one
  // by archetype when a thread is active, and one at random otherwise.
  // The legacy keys `license`, `detention`, `portal`, `sumrak` are kept
  // because the plan's `_verifyLicense` still refers to `license`.
  static const Map<String, List<String>> checklistItems = {
    // inspection archetype
    'license': [
      'Печать светлой стороны',
      'Отметка о регистрации',
      'Срок действия',
    ],
    'inspection_seals': ['Целостность печати', 'Подпись', 'Дата осмотра'],

    // chase archetype
    'detention': ['Зачитать протокол', 'Изъять артефакты', 'Доставить в отдел'],
    'chase_intercept': ['Координаты', 'Оцепление', 'Задержание'],

    // interrogation archetype
    'interrogation_witness': ['Установочные данные', 'Показания', 'Свидетели'],
    'interrogation_identification': ['Приметы', 'Фотография', 'Заключение'],

    // incident archetype
    'portal': ['Замерить фон', 'Зафиксировать координаты', 'Установить печать'],
    'sumrak': ['Проверить вход', 'Осмотреть тени', 'Закрыть визор'],

    // routine archetype
    'routine_shift': ['Инструктаж', 'Снаряжение', 'Отчёт'],
    'routine_patrol': ['Маршрут', 'Посты', 'Замечания'],

    // common
    'common_inspection': ['Общее состояние', 'Следы', 'Замечания'],
  };

  // Which checklist kinds belong to which archetype.
  static const Map<ThreadArchetype, List<String>> checklistKindsByArchetype = {
    ThreadArchetype.inspection: ['license', 'inspection_seals'],
    ThreadArchetype.chase: ['detention', 'chase_intercept'],
    ThreadArchetype.interrogation: [
      'interrogation_witness',
      'interrogation_identification',
    ],
    ThreadArchetype.incident: ['portal', 'sumrak'],
    ThreadArchetype.routine: ['routine_shift', 'routine_patrol'],
  };

  // Flat pool of checklist kinds for callers that pick without an
  // archetype.
  static const List<String> checklistKinds = [
    'license',
    'inspection_seals',
    'detention',
    'chase_intercept',
    'interrogation_witness',
    'interrogation_identification',
    'portal',
    'sumrak',
    'routine_shift',
    'routine_patrol',
    'common_inspection',
  ];

  // ---- Other beings ----

  // Kinds of Other in the plan state.
  static const List<String> otherKinds = [
    'vampire',
    'darkMage',
    'lightMage',
    'werewolf',
    'shapeShifter',
    'undetermined',
  ];

  // Participant names by Other kind; generic Russian names, no direct
  // reference to published characters.
  static const Map<String, List<String>> otherNames = {
    'vampire': ['Валерий', 'Борис', 'Инна', 'Генрих'],
    'darkMage': ['Тимур', 'Алиса', 'Захар', 'Дина'],
    'lightMage': ['Сергей', 'Светлана', 'Олег', 'Анна'],
    'werewolf': ['Илья', 'Мария', 'Данила', 'Наталья'],
    'shapeShifter': ['Лариса', 'Константин', 'Роза', 'Анатолий'],
    'undetermined': ['Антон', 'Юра', 'Оля', 'Женя'],
  };

  // ---- Places for geo coordinates ----

  // Moscow place names with approximate coordinates for attachGeo.
  static const List<({String name, double lat, double lon})> places = [
    (name: 'Патриаршие', lat: 55.7637, lon: 37.5926),
    (name: 'Китай-город', lat: 55.7539, lon: 37.6298),
    (name: 'Таганка', lat: 55.7403, lon: 37.6536),
    (name: 'Пресня', lat: 55.7588, lon: 37.5704),
    (name: 'Останкино', lat: 55.8198, lon: 37.6404),
    (name: 'Юго-Западная', lat: 55.6634, lon: 37.4832),
    (name: 'Арбат', lat: 55.7501, lon: 37.5925),
    (name: 'Курский вокзал', lat: 55.7582, lon: 37.6601),
    (name: 'Проспект Мира', lat: 55.7796, lon: 37.6324),
    (name: 'Новослободская', lat: 55.7796, lon: 37.5958),
  ];

  // ---- Plot threads ----

  // Twelve named threads across five archetypes; each active thread
  // doubles the weight of its next beat. The plan keeps up to
  // `target_threads` active at any time.
  static const List<PlotThread> threads = [
    // inspection
    PlotThread(
      name: 'inspection-license-sweep',
      archetype: ThreadArchetype.inspection,
      routineName: 'Проверка лицензии',
      otherKind: 'lightMage',
      beats: ['spawnOther', 'verifyLicense', 'writeObservation', 'writeReport'],
      summary: 'Внеплановая проверка лицензий: инспектор, проверка, отчёт.',
    ),
    PlotThread(
      name: 'inspection-archive-audit',
      archetype: ThreadArchetype.inspection,
      routineName: 'Ревизия архива',
      otherKind: 'undetermined',
      beats: ['verifyLicense', 'attachFile', 'writeObservation', 'writeReport'],
      summary: 'Ревизия архива: сверка документов и выгрузка выписки.',
    ),
    PlotThread(
      name: 'inspection-portal-seal',
      archetype: ThreadArchetype.inspection,
      routineName: 'Проверка печати',
      otherKind: 'lightMage',
      beats: ['attachGeo', 'attachPhoto', 'writeObservation', 'writeReport'],
      summary: 'Проверка печати портала: замеры, фотофиксация, наблюдение.',
    ),

    // chase
    PlotThread(
      name: 'chase-sadovoe',
      archetype: ThreadArchetype.chase,
      routineName: 'Перехват',
      otherKind: 'vampire',
      beats: [
        'nightCall',
        'respondToCall',
        'attachGeo',
        'apprehendOther',
        'writeReport',
      ],
      summary: 'Перехват на Садовом: вызов, преследование, задержание.',
    ),
    PlotThread(
      name: 'chase-metro',
      archetype: ThreadArchetype.chase,
      routineName: 'Выезд по вызову',
      otherKind: 'werewolf',
      beats: [
        'nightCall',
        'respondToCall',
        'attachPhoto',
        'apprehendOther',
        'writeReport',
      ],
      summary: 'Погоня в метро: вызов, выезд, фотофиксация, задержание.',
    ),
    PlotThread(
      name: 'chase-station',
      archetype: ThreadArchetype.chase,
      routineName: 'Задержание',
      otherKind: 'shapeShifter',
      beats: ['spawnOther', 'attachPhoto', 'apprehendOther', 'writeReport'],
      summary: 'Задержание на вокзале: опознан по фото, задержан.',
    ),

    // interrogation
    PlotThread(
      name: 'interrogation-witness',
      archetype: ThreadArchetype.interrogation,
      routineName: 'Опрос свидетеля',
      otherKind: 'undetermined',
      beats: [
        'spawnOther',
        'writeTextTrace',
        'writeObservation',
        'writeReport',
      ],
      summary: 'Опрос свидетеля: показания записаны, наблюдение, отчёт.',
    ),
    PlotThread(
      name: 'interrogation-detainee',
      archetype: ThreadArchetype.interrogation,
      routineName: 'Допрос задержанного',
      otherKind: 'darkMage',
      beats: ['spawnOther', 'negotiateOther', 'writeTextTrace', 'writeReport'],
      summary: 'Допрос задержанного: переговоры, показания, отчёт.',
    ),

    // incident
    PlotThread(
      name: 'incident-sumrak-breach',
      archetype: ThreadArchetype.incident,
      routineName: 'Прорыв Сумрака',
      otherKind: 'undetermined',
      beats: [
        'openPortal',
        'attachGeo',
        'attachPhoto',
        'closePortal',
        'writeReport',
      ],
      summary: 'Прорыв Сумрака: портал открыт, зафиксирован, закрыт.',
    ),
    PlotThread(
      name: 'incident-portal-anomaly',
      archetype: ThreadArchetype.incident,
      routineName: 'Аномалия на объекте',
      otherKind: 'undetermined',
      beats: ['openPortal', 'attachAudio', 'closePortal', 'writeReport'],
      summary: 'Аномалия на объекте: портал, аудиозапись, закрытие.',
    ),

    // routine
    PlotThread(
      name: 'routine-patrol-night',
      archetype: ThreadArchetype.routine,
      routineName: 'Ночной патруль',
      otherKind: 'lightMage',
      beats: [
        'writeTextTrace',
        'attachPhoto',
        'writeObservation',
        'writeReport',
      ],
      summary: 'Ночной патруль: заметки, фотофиксация, наблюдение, отчёт.',
    ),
    PlotThread(
      name: 'routine-shift-handover',
      archetype: ThreadArchetype.routine,
      routineName: 'Сдача смены',
      otherKind: 'lightMage',
      beats: [
        'createChecklist',
        'updateChecklistItems',
        'writeObservation',
        'writeReport',
      ],
      summary: 'Сдача смены: чек-лист, отметки, наблюдение, отчёт.',
    ),
  ];

  // ---- Pickers ----

  static String pickName(Random rng, List<String> names) =>
      names[rng.nextInt(names.length)];

  static String pickText(
    Random rng,
    String slot, {
    required NoteLength length,
  }) {
    final source = switch (length) {
      NoteLength.short => slotTextsShort,
      NoteLength.medium => slotTextsMedium,
      NoteLength.long => slotTextsLong,
    };
    final list = source[slot] ?? const <String>['—'];
    return list[rng.nextInt(list.length)];
  }

  static ({String name, double lat, double lon}) pickPlace(Random rng) =>
      places[rng.nextInt(places.length)];

  static PlotThread pickThread(Random rng) =>
      threads[rng.nextInt(threads.length)];

  static String pickOtherName(Random rng, String kind) {
    final names = otherNames[kind] ?? const ['—'];
    return names[rng.nextInt(names.length)];
  }

  // Picks a routine name from a specific archetype, falling back to the
  // flat pool when no archetype is given.
  static String pickRoutineName(Random rng, {ThreadArchetype? archetype}) {
    if (archetype == null) return pickName(rng, routineNames);
    final names = routineNamesByArchetype[archetype] ?? routineNames;
    return pickName(rng, names);
  }

  // Fresh list per call so the plan can mark items done without mutating
  // the vocabulary.
  static List<String> pickChecklistItems(Random rng) {
    final kind = checklistKinds[rng.nextInt(checklistKinds.length)];
    return List<String>.from(checklistItems[kind]!);
  }

  // Same as pickChecklistItems but constrained to the archetype's kinds.
  static List<String> pickChecklistItemsForArchetype(
    Random rng,
    ThreadArchetype archetype,
  ) {
    final kinds = checklistKindsByArchetype[archetype] ?? checklistKinds;
    final kind = kinds[rng.nextInt(kinds.length)];
    return List<String>.from(checklistItems[kind]!);
  }

  // ---- Minimal media payloads ----

  // Minimal valid JPEG: a 1x1 white pixel with a JFIF header, one DQT,
  // one SOF0, two DHT, one SOS, and a short entropy-coded block. File
  // type detection works and most viewers open it.
  static Uint8List minimalJpeg() => Uint8List.fromList(
    base64Decode(
      '/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkS'
      'Ew8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAAL'
      'CAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAA'
      'AAAAAAAAAAD/2gAIAQEAAD8AKp//2Q==',
    ),
  );

  // Minimal valid WAV: 44-byte header, zero-length data. Any player that
  // accepts an empty PCM stream will open it.
  static Uint8List minimalWav() {
    return Uint8List.fromList(<int>[
      0x52, 0x49, 0x46, 0x46, // 'RIFF'
      0x24, 0x00, 0x00, 0x00, // chunk size = 36
      0x57, 0x41, 0x56, 0x45, // 'WAVE'
      0x66, 0x6D, 0x74, 0x20, // 'fmt '
      0x10, 0x00, 0x00, 0x00, // sub-chunk size = 16
      0x01, 0x00, // PCM
      0x01, 0x00, // 1 channel
      0x44, 0xAC, 0x00, 0x00, // sample rate = 44100
      0x88, 0x58, 0x01, 0x00, // byte rate = 88200
      0x02, 0x00, // block align = 2
      0x10, 0x00, // bits per sample = 16
      0x64, 0x61, 0x74, 0x61, // 'data'
      0x00, 0x00, 0x00, 0x00, // data size = 0
    ]);
  }

  // Minimal valid MP4: an ftyp box (ISO BMFF, major brand isom) and an
  // empty mdat. File type detection works; viewers requiring a video
  // track may reject, but the file is a well-formed container.
  static Uint8List minimalMp4() {
    return Uint8List.fromList(<int>[
      0x00, 0x00, 0x00, 0x20, // ftyp size = 32
      0x66, 0x74, 0x79, 0x70, // 'ftyp'
      0x69, 0x73, 0x6F, 0x6D, // major brand = 'isom'
      0x00, 0x00, 0x02, 0x00, // minor version = 512
      0x69, 0x73, 0x6F, 0x6D, // compatible brand 'isom'
      0x69, 0x73, 0x6F, 0x32, // compatible brand 'iso2'
      0x61, 0x76, 0x63, 0x31, // compatible brand 'avc1'
      0x6D, 0x70, 0x34, 0x31, // compatible brand 'mp41'
      0x00, 0x00, 0x00, 0x08, // mdat size = 8
      0x6D, 0x64, 0x61, 0x74, // 'mdat'
    ]);
  }
}

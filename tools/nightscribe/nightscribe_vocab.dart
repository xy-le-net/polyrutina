// tools/nightscribe/nightscribe_vocab.dart
// Night Watch-themed vocabulary for the nightscribe test-data generator:
// root and branch field names, routine names, note texts in three length
// tiers by slot, checklist item sets, Other-being kinds and names, Moscow
// place names for geo coordinates, six plot threads with named beats,
// and minimal valid media payloads (JPEG, WAV, MP4) used when the plan
// attaches synthetic files.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Note length tier, matching the pisar convention.
enum NoteLength { short, medium, long }

/// One plot thread: a named chain of beats bound to an Other kind and a
/// preferred routine. The plan tries `findRoutineByName(routineName)`
/// before activating; if missing, it creates a routine with that name.
/// Each active thread doubles the weight of its next beat's action kind.
class PlotThread {
  final String name;
  final String routineName;
  final String otherKind;
  final List<String> beats;
  final String summary;

  const PlotThread({
    required this.name,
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

  // Root field names; the first is used for the single root created at
  // plan start, the rest are rarely chosen extra roots.
  static const List<String> fieldRoots = [
    'Патруль',
    'Дневной дозор',
    'Тёмный отдел',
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

  static const List<String> routineNames = [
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
  ];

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

  // Named checklist kinds; the plan picks one when creating a checklist.
  static const Map<String, List<String>> checklistItems = {
    'license': [
      'Печать светлой стороны',
      'Отметка о регистрации',
      'Срок действия',
    ],
    'detention': ['Зачитать протокол', 'Изъять артефакты', 'Доставить в отдел'],
    'portal': ['Замерить фон', 'Зафиксировать координаты', 'Установить печать'],
    'sumrak': ['Проверить вход', 'Осмотреть тени', 'Закрыть визор'],
  };

  static const List<String> checklistKinds = [
    'license',
    'detention',
    'portal',
    'sumrak',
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

  // Six named threads; each active thread doubles the weight of its next
  // beat. The plan keeps up to `target_threads` active at any time.
  static const List<PlotThread> threads = [
    PlotThread(
      name: 'dark-mage-stolen-license',
      routineName: 'Проверка лицензии',
      otherKind: 'darkMage',
      beats: [
        'verifyLicense',
        'negotiateOther',
        'apprehendOther',
        'writeReport',
      ],
      summary: 'Тёмный маг с украденной лицензией задержан после проверки.',
    ),
    PlotThread(
      name: 'vampire-in-metro',
      routineName: 'Выезд по вызову',
      otherKind: 'vampire',
      beats: [
        'nightCall',
        'respondToCall',
        'attachPhoto',
        'apprehendOther',
        'writeReport',
      ],
      summary: 'Вампир в метро: вызов, выезд, задержание, отчёт.',
    ),
    PlotThread(
      name: 'portal-at-patriarshiye',
      routineName: 'Закрытие портала',
      otherKind: 'undetermined',
      beats: ['openPortal', 'attachGeo', 'closePortal', 'writeReport'],
      summary: 'Портал в Патриарших: открыт, зафиксирован, закрыт.',
    ),
    PlotThread(
      name: 'inspection-from-watch',
      routineName: 'Патруль',
      otherKind: 'lightMage',
      beats: ['verifyLicense', 'writeObservation', 'writeReport'],
      summary: 'Инспекция из Дозора: проверка лицензий, наблюдение, отчёт.',
    ),
    PlotThread(
      name: 'werewolf-on-outskirts',
      routineName: 'Обход Сумрака',
      otherKind: 'werewolf',
      beats: ['spawnOther', 'negotiateOther', 'attachAudio', 'writeReport'],
      summary: 'Оборотень на окраине: опознан, переговоры, аудиозапись.',
    ),
    PlotThread(
      name: 'shapeshifter-at-station',
      routineName: 'Идентификация Иного',
      otherKind: 'shapeShifter',
      beats: ['spawnOther', 'attachPhoto', 'apprehendOther', 'writeReport'],
      summary: 'Перевёртыш на вокзале: опознан по фото, задержан.',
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

  // Fresh list per call so the plan can mark items done without mutating
  // the vocabulary.
  static List<String> pickChecklistItems(Random rng) {
    final kind = checklistKinds[rng.nextInt(checklistKinds.length)];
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

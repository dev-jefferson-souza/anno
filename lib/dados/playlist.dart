import 'fonte_de_videos.dart';

class Playlist {
  const Playlist(this.id, this.nome, [this.itens = const []]);

  final String id;
  final String nome;
  final List<ItemVideo> itens;

  bool tem(String videoId) => itens.any((v) => v.id == videoId);

  /// Soma do que se sabe. Vídeo sem duração não conta.
  Duration get duracao =>
      itens.fold(Duration.zero, (s, v) => s + (v.duracao ?? Duration.zero));

  Playlist copia({String? nome, List<ItemVideo>? itens}) =>
      Playlist(id, nome ?? this.nome, itens ?? this.itens);

  Map<String, Object?> paraJson() => {
        'id': id,
        'nome': nome,
        'itens': [for (final v in itens) v.paraJson()],
      };

  static Playlist deJson(Map<String, Object?> j) => Playlist(
        j['id']! as String,
        j['nome']! as String,
        [
          for (final x in j['itens']! as List)
            ItemVideo.deJson((x as Map).cast<String, Object?>())
        ],
      );
}

/// Tira de [de] e põe em [para], com os índices de antes da mudança.
List<T> mover<T>(List<T> lista, int de, int para) {
  final copia = [...lista];
  copia.insert(para, copia.removeAt(de));
  return copia;
}

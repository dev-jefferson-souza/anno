import 'package:flutter_test/flutter_test.dart';
import 'package:videos/dados/leitor_de_relacionados.dart';

void main() {
  test('lê os dois formatos e ignora o que não é vídeo', () {
    final r = lerRelacionados({
      'contents': {
        'twoColumnWatchNextResults': {
          'secondaryResults': {
            'secondaryResults': {
              'results': [
                {
                  'lockupViewModel': {
                    'contentId': 'aaa',
                    'contentType': 'LOCKUP_CONTENT_TYPE_VIDEO',
                    'contentImage': {
                      'thumbnailViewModel': {
                        'overlays': [
                          {
                            'x': {'text': '3:05'}
                          }
                        ]
                      }
                    },
                    'metadata': {
                      'lockupMetadataViewModel': {
                        'title': {'content': 'Novo'},
                        'metadata': {
                          'contentMetadataViewModel': {
                            'metadataRows': [
                              {
                                'metadataParts': [
                                  {
                                    'text': {'content': 'Canal'}
                                  }
                                ]
                              },
                              {
                                'metadataParts': [
                                  {
                                    'text': {
                                      'content': '1,2 mi de visualizações'
                                    }
                                  },
                                  {
                                    'text': {'content': 'há 9 anos'}
                                  }
                                ]
                              }
                            ]
                          }
                        }
                      }
                    }
                  }
                },
                {
                  'lockupViewModel': {
                    'contentId': 'lista',
                    'contentType': 'LOCKUP_CONTENT_TYPE_PLAYLIST'
                  }
                },
                {
                  'compactVideoRenderer': {
                    'videoId': 'bbb',
                    'title': {'simpleText': 'Antigo'},
                    'longBylineText': {
                      'runs': [
                        {'text': 'Outro'}
                      ]
                    },
                    'lengthText': {'simpleText': '1:00:00'},
                    'publishedTimeText': {'simpleText': '9 years ago'}
                  }
                }
              ]
            }
          }
        }
      }
    });
    expect([for (final v in r) v.titulo], ['Novo', 'Antigo']);
    expect(r[0].canal, 'Canal');
    expect(r[0].duracao, const Duration(minutes: 3, seconds: 5));
    expect(r[0].visualizacoes, 1200000);
    expect(r[0].dataTexto, 'há 9 anos');
    expect(r[1].duracao, const Duration(hours: 1));
    expect(lerRelacionados(null), isEmpty);
  });

  test('busca dentro do canal: vídeos e continuação', () {
    final r = lerBuscaNoCanal({
      'contents': [
        {
          'videoRenderer': {
            'videoId': 'v1',
            'title': {
              'runs': [
                {'text': 'Um '},
                {'text': 'vídeo'}
              ]
            },
            'publishedTimeText': {'simpleText': 'há 9 anos'},
          }
        },
        {
          'continuationItemRenderer': {
            'continuationEndpoint': {
              'continuationCommand': {'token': 'MAIS'}
            }
          }
        }
      ]
    });
    expect(r.itens.single.titulo, 'Um vídeo');
    expect(r.proxima, 'MAIS');
    final item = r.itens.single.doCanal('UC1', 'Dona');
    expect((item.canal, item.canalId), ('Dona', 'UC1'));
  });

  test('país do canal e continuações', () {
    expect(
        lerPais({
          'a': [
            {
              'aboutChannelViewModel': {'country': 'Brasil'}
            }
          ]
        }),
        'Brasil');
    expect(lerPais({'aboutChannelViewModel': <String, Object?>{}}), '');
    expect(lerPais({'country': 'Brasil'}), isNull);
    expect(
        lerContinuacoes([
          {
            'continuationCommand': {'token': 'outros'}
          },
          {
            'x': {
              'continuationCommand': {'token': 'sobre'}
            }
          },
          {
            'continuationCommand': {'token': 'sobre'}
          },
        ]),
        ['outros', 'sobre']);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/leitor_de_comentarios.dart';

void main() {
  test('formato atual: texto nas mutations e próxima leva', () {
    Map<String, dynamic> c(String t, String q, {int nivel = 0}) => {
          'payload': {
            'commentEntityPayload': {
              'properties': {
                'content': {'content': t},
                'publishedTime': q,
                'replyLevel': nivel,
              },
              'author': {'displayName': '@ana'},
            }
          }
        };
    final r = lerComentarios({
      'onResponseReceivedEndpoints': [
        {
          'reloadContinuationItemsCommand': {
            'continuationItems': [
              {'commentThreadRenderer': <String, dynamic>{}},
              {
                'continuationItemRenderer': {
                  'continuationEndpoint': {
                    'continuationCommand': {'token': 'PROXIMA'}
                  }
                }
              }
            ]
          }
        }
      ],
      'frameworkUpdates': {
        'entityBatchUpdate': {
          'mutations': [
            c('Boa', '9 years ago'),
            {'payload': <String, dynamic>{}},
            c('Resposta', '9 years ago', nivel: 1),
          ]
        }
      },
    });
    expect(r.itens.single.texto, 'Boa');
    expect(r.itens.single.autor, '@ana');
    expect(r.proxima, 'PROXIMA');
  });

  test('resposta estranha não estoura', () {
    expect(lerComentarios({}).itens, isEmpty);
    expect(
        lerComentarios({'onResponseReceivedEndpoints': 'x'}).proxima, isNull);
    expect(enderecoDosComentarios(null), isNull);
  });

  test('data também em português', () {
    final natal = DateTime.utc(2026, 12, 25);
    expect(const Periodo(2017).decidir('há 9 anos', natal), Decisao.dentro);
    expect(const Periodo(2017).decidir('há 2 meses (editado)', natal),
        Decisao.fora);
  });

  test('curtidas, foto, dono do canal e onde estão as respostas', () {
    final r = lerComentarios({
      'onResponseReceivedEndpoints': [
        {
          'reloadContinuationItemsCommand': {
            'continuationItems': [
              {
                'commentThreadRenderer': {
                  'commentViewModel': {
                    'commentViewModel': {'commentId': 'A'}
                  },
                  'replies': {
                    'commentRepliesRenderer': {
                      'contents': [
                        {
                          'continuationItemRenderer': {
                            'continuationEndpoint': {
                              'continuationCommand': {'token': 'RESP'}
                            }
                          }
                        }
                      ]
                    }
                  }
                }
              },
            ]
          }
        }
      ],
      'frameworkUpdates': {
        'entityBatchUpdate': {
          'mutations': [
            for (final id in ['A', 'B'])
              {
                'payload': {
                  'commentEntityPayload': {
                    'properties': {
                      'commentId': id,
                      'content': {'content': 'Texto $id'},
                      'publishedTime': 'há 9 anos',
                      'replyLevel': 0,
                    },
                    'author': {
                      'displayName': '@x',
                      'avatarThumbnailUrl': 'https://exemplo.test/f',
                      'isCreator': id == 'A',
                    },
                    'toolbar': {'likeCountNotliked': '852 mil'},
                  }
                }
              }
          ]
        }
      },
    });
    final [a, b] = r.itens;
    expect(a.tokenDasRespostas, 'RESP');
    expect(b.tokenDasRespostas, isNull);
    expect(a.curtidas, '852 mil');
    expect(a.foto!.host, 'exemplo.test');
    expect(a.doCanal, isTrue);
    expect(r.proxima, isNull, reason: 'as respostas não são a próxima leva');
  });

  test('respostas: só o segundo nível, e o botão de mostrar mais', () {
    final resposta = <String, dynamic>{
      'onResponseReceivedEndpoints': [
        {
          'appendContinuationItemsAction': {
            'continuationItems': [
              {
                'continuationItemRenderer': {
                  'button': {
                    'buttonRenderer': {
                      'command': {
                        'continuationCommand': {'token': 'MAIS'}
                      }
                    }
                  }
                }
              }
            ]
          }
        }
      ],
      'frameworkUpdates': {
        'entityBatchUpdate': {
          'mutations': [
            for (final n in [0, 1])
              {
                'payload': {
                  'commentEntityPayload': {
                    'properties': {
                      'content': {'content': 'Nível $n'},
                      'publishedTime': 'há 9 anos',
                      'replyLevel': n,
                    },
                    'author': {'displayName': '@x'},
                  }
                }
              }
          ]
        }
      },
    };
    final r = lerRespostas(resposta);
    expect(r.itens.single.texto, 'Nível 1');
    expect(r.proxima, 'MAIS');
    expect(lerComentarios(resposta).itens.single.texto, 'Nível 0');
  });
}

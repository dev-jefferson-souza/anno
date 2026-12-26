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
}

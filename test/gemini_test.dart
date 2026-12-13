import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/common/ai.dart';

void main() {
  test('links come from search results, https only and once each', () {
    final reply = readReply({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': 'Try SWaCH<bos>.'},
              {'text': ' It is in Pune.'},
            ],
          },
          'groundingMetadata': {
            'groundingChunks': [
              {
                'web': {'uri': 'https://a.example/1', 'title': 'a.example'},
              },
              {
                'web': {'uri': 'https://a.example/2', 'title': 'a.example'},
              },
              {
                'web': {'uri': 'javascript:alert(1)', 'title': 'bad'},
              },
            ],
            'webSearchQueries': ['recycling Pune'],
          },
        },
      ],
    })!;
    expect(reply.text, 'Try SWaCH. It is in Pune.');
    expect(reply.links.map((l) => l.url), ['https://a.example/1']);
    expect(reply.searches, ['recycling Pune']);
  });

  test('a response without text is rejected', () {
    expect(readReply({}), isNull);
    expect(readReply({'candidates': []}), isNull);
  });
}

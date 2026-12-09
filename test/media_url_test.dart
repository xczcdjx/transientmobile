import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/utils/media_url.dart';

void main() {
  const domain = 'https://cdn.example.com/static///';
  test('prefix each upload directory, strip legacy static, and trim domain',
      () {
    for (final directory in [
      'mediaLet',
      'mediaLg',
      'mediaMus',
      'mediaMul',
      'mediaMusHandler'
    ]) {
      expect(mergeStaticImgLink('/$directory/a.png', domain),
          'https://cdn.example.com/static/$directory/a.png');
      expect(mergeStaticImgLink('/static/$directory/a.png', domain),
          'https://cdn.example.com/static/$directory/a.png');
    }
    expect(mergeStaticImgLink(null, domain), isNull);
    expect(mergeStaticImgLink('/mediaLg/a.png'), '/mediaLg/a.png');
    for (final url in [
      'https://other.example.com/a#x',
      'blob:abc',
      'data:image/png;base64,abc',
      '//other.example.com/a',
      '/mediaLgOther/a'
    ]) {
      expect(mergeStaticLink(url, domain), url);
    }
  });

  test('encode raw and mixed paths while retaining query and existing escapes',
      () {
    expect(
        mergeStaticLink(
            '/static/mediaMus/歌曲 #1%20mix%bad%.mp3?x=%2F&v=1', domain),
        'https://cdn.example.com/static/mediaMus/%E6%AD%8C%E6%9B%B2%20%231%20mix%bad%25.mp3?x=%2F&v=1');
    final url = mergeStaticLink('/mediaMusHandler/a#b.flac', domain);
    expect(Uri.parse(url).fragment, isEmpty);
    expect(Uri.decodeComponent(Uri.parse(url).path),
        '/static/mediaMusHandler/a#b.flac');
    expect(mergeStaticLink(url, domain), url);
    expect(mergeStaticLink('https://cdn.example.com/mediaLg/a #b.png?size=20'),
        'https://cdn.example.com/mediaLg/a%20%23b.png?size=20');
  });

  test('rich text handles quote styles, case, spacing and external src', () {
    expect(
        concatImgNodeUrl(
            '''<img src="/mediaLg/a#b.png"><img SRC = '/static/mediaLet/x.png'><img src="https://other/a.png">''',
            domain),
        '''<img src="https://cdn.example.com/static/mediaLg/a%23b.png"><img SRC = 'https://cdn.example.com/static/mediaLet/x.png'><img src="https://other/a.png">''');
  });
}

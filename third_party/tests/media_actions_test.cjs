// Run with NODE_PATH pointing at DevEco Studio's hvigor/node_modules.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require('typescript');
const avSession = {
  LoopMode: { LOOP_MODE_LIST: 2, LOOP_MODE_SINGLE: 1, LOOP_MODE_SHUFFLE: 3 },
  PlaybackState: { PLAYBACK_STATE_PAUSE: 2 },
  SkipIntervals: { SECONDS_10: 10 },
};
const logo = { kind: 'PixelMap' };
const image = { createImageSource: () => ({ createPixelMapSync: () => logo, release() {} }) };
function load(file, name) {
  const src = fs.readFileSync(path.join(__dirname, '../audio_service_ohos/ohos/src/main/ets', file + '.ets'), 'utf8')
    .replace(/^import[^;]*;/gm, '').replace(/export (default )?/g, '');
  const js = ts.transpile(src, { target: ts.ScriptTarget.ES2020 });
  return new Function('image', 'Log', 'avSession', 'AudioProcessingState', js + ';return ' + name)(
    image, { i() {}, w() {}, e(tag, msg) { if (msg.includes('catch')) throw Error(msg); } }, avSession, { completed: 5 });
}
(async () => {
  const Service = load('AudioService', 'AudioService');
  let reads = 0;
  const service = new Service({ resourceManager: { getRawFileContentSync(asset) {
    assert.equal(asset, 'flutter_assets/assets/images/logo.png');
    reads++;
    return fs.readFileSync(path.join(__dirname, '../../assets/images/logo.png'));
  } } });
  const cards = [];
  const handle = Object.create(load('AudioServicePlugin', 'AudioServiceHandle').prototype);
  const events = {}, calls = [], state = {};
  handle.handleMethodChannel = { invokeMethod: (name, args) => calls.push([name, args]) };
  service.session = {
    on: (key, cb) => events[key] = cb,
    setAVMetadata: async data => {
      if (data.mediaImage === 'https://example.com/broken') throw Error('invalid artwork');
      cards.push(data);
    },
    activate: async () => {},
    setAVPlaybackState: async data => Object.assign(state, data),
  };
  service.setSessionCallback(handle.sessionCallback.bind(handle));
  service.setListenerForMesFromController(service.session);
  events.setLoopMode(2);
  events.toggleFavorite('42');
  assert.equal(calls[0][0], 'customAction');
  assert.equal(calls[0][1].get('name'), 'cycleMode');
  assert.equal(calls[1][1].get('name'), 'toggleFavorite');
  assert.equal(calls[1][1].get('extras').get('assetId'), '42');
  await service.setMediaItem(new Map([['id', '42'], ['extras', new Map([['isFavorite', true]])]]));
  for (const [shuffle, repeat, expected] of [[0, 2, 2], [1, 2, 3], [0, 1, 1]]) {
    await service.setAVPlaybackState(new Map([['shuffleMode', shuffle], ['repeatMode', repeat]]));
    assert.equal(state.loopMode, expected);
    assert.equal(state.isFavorite, true);
  }
  await service.setMediaItem(new Map([['id', '43']]));
  assert.equal(state.isFavorite, false);
  const cover = 'https://example.com/a.jpg';
  await Promise.all([
    service.setMediaItem(new Map([['id', 'a'], ['artUri', cover], ['artist', 'old lyric']])),
    service.setMediaItem(new Map([['id', 'b'], ['artUri', ''], ['title', 'B'], ['artist', 'Singer · Album']])),
  ]);
  assert.equal(cards.at(-2).mediaImage, cover);
  assert.equal(cards.at(-1).mediaImage, logo);
  assert.equal(cards.at(-1).title, 'B');
  assert.equal(cards.at(-1).artist, 'Singer · Album');
  await service.setMediaItem(new Map([['id', 'c'], ['artUri', 'https://example.com/broken']]));
  assert.equal(cards.at(-1).assetId, 'c');
  assert.equal(cards.at(-1).mediaImage, logo);
  assert.equal(reads, 1);
  console.log('PASS AVSession actions, mode mapping, favorite reset, metadata and fallback cover');
})();

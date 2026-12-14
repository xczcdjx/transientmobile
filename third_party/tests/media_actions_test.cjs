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
function load(file, name) {
  const src = fs.readFileSync(path.join(__dirname, '../audio_service_ohos/ohos/src/main/ets', file + '.ets'), 'utf8')
    .replace(/^import[^;]*;/gm, '').replace(/export (default )?/g, '');
  const js = ts.transpile(src, { target: ts.ScriptTarget.ES2020 });
  return new Function('Log', 'avSession', 'AudioProcessingState', js + ';return ' + name)(
    { i() {}, w() {}, e(tag, msg) { if (msg.includes('catch')) throw Error(msg); } }, avSession, { completed: 5 });
}
(async () => {
  const Service = load('AudioService', 'AudioService');
  const service = new Service();
  const handle = Object.create(load('AudioServicePlugin', 'AudioServiceHandle').prototype);
  const events = {}, calls = [], state = {};
  handle.handleMethodChannel = { invokeMethod: (name, args) => calls.push([name, args]) };
  service.session = {
    on: (key, cb) => events[key] = cb,
    setAVMetadata: async () => {},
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
  console.log('PASS AVSession actions, mode mapping, favorite reset');
})();

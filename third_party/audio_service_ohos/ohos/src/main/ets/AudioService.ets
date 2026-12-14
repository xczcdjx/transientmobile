/*
* Copyright (c) 2024 SwanLink (Jiangsu) Technology Development Co., LTD.
* Licensed under the Apache License, Version 2.0 (the "License");
* you may not use this file except in compliance with the License.
* You may obtain a copy of the License at
*
*     http://www.apache.org/licenses/LICENSE-2.0
*
* Unless required by applicable law or agreed to in writing, software
* distributed under the License is distributed on an "AS IS" BASIS,
* WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
* See the License for the specific language governing permissions and
* limitations under the License.
*/

import { common, Context, UIAbility, WantAgent, wantAgent } from '@kit.AbilityKit';
import { avSession } from '@kit.AVSessionKit';
import { BusinessError, Callback } from '@kit.BasicServicesKit';
import { Any, Log } from '@ohos/flutter_ohos';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { SessionParameter, AudioProcessingState } from './AudioProcessingState';
import { JSON } from '@kit.ArkTS';
import { audio } from '@kit.AudioKit';
import { image } from '@kit.ImageKit';

const TAG: string = "AudioService";

export default class AudioService {
  private context: Context
  private ability: UIAbility
  private session: avSession.AVSession | null = null
  private sessionCallback: Callback<SessionParameter> | null = null
  private avMetadata: avSession.AVMetadata = {
    assetId: '0'
  }
  private isFavorite: boolean = false
  private isStartContinuousTask = false
  private wantsContinuousTask = false
  private continuousTaskQueue: Promise<void> = Promise.resolve()
  private queueItems: avSession.AVQueueItem[] = []
  private fastForwardInterval: avSession.SkipIntervals = avSession.SkipIntervals.SECONDS_10
  private mediaType: avSession.AVSessionType = 'audio'

  constructor(context: Context, ability: UIAbility) {
    this.context = context
    this.ability = ability
    // this.createSession()
  }

  setFastForwardInterval(data: number) {
    let interval: number = data / 1000
    if (Object.values(avSession.SkipIntervals).includes(interval)) {
      this.fastForwardInterval = interval
    }
  }


  setQueueItems(queue: Map<Any, Any>) {
    try {
      queue.forEach((data: Map<string, Any>, key: number) => {
        let id: string = data.get('id')
        let title: string = data.get('title')
        let album: string = data.get('album')
        let artist: string = data.get('artist')
        let genre: number = data.get('genre')
        let duration: number = data.get('duration')
        let artUri: string = data.get('artUri')
        let playable: string = data.get('playable')
        let displayTitle: string = data.get('displayTitle')
        let displaySubtitle: string = data.get('displaySubtitle')
        let displayDescription: string = data.get('displayDescription')
        let rating: string = data.get('rating')
        let extras: Any = data.get('extras')
        this.queueItems.push({
          itemId: key,
          description: {
            assetId: id,
            title: title,
            albumTitle: album,
            artist: artist,
            displayTags: genre,
            duration: duration,
            mediaUri: artUri,
            extras: extras
          }
        })
      })
      this.session?.setAVQueueItems(this.queueItems)
    } catch (e) {
      Log.e(TAG, "AudioService setQueueItems catch " + JSON.stringify(e));
    }
  }

  setSessionCallback(sessionCallback: Callback<SessionParameter>) {
    this.sessionCallback = sessionCallback
  }

  private logo?: image.PixelMap
  private metadataQueue: Promise<void> = Promise.resolve()

  private defaultCover(): image.PixelMap {
    if (!this.logo) {
      const bytes = this.context.resourceManager.getRawFileContentSync('flutter_assets/assets/images/logo.png')
      const source = image.createImageSource(bytes.buffer as ArrayBuffer)
      this.logo = source.createPixelMapSync()
      source.release()
    }
    return this.logo
  }

  setMediaItem(mediaItem: Map<string, Any>): Promise<void> {
    // Serialize AVSession writes so an old cover cannot finish after the new track.
    this.metadataQueue = this.metadataQueue.then((): Promise<void> => this.publishMetadata(mediaItem))
    return this.metadataQueue
  }

  private async publishMetadata(mediaItem: Map<string, Any>): Promise<void> {
    try {
      const extras: Map<string, Any> = mediaItem.get('extras')
      const favorite = extras?.get('isFavorite') === true
      const id: string = mediaItem.get('id')
      const favoriteChanged = favorite !== this.isFavorite || this.avMetadata.assetId !== id
      this.isFavorite = favorite
      if (extras?.has('mediaType')) {
        this.mediaType = extras.get('mediaType') as avSession.AVSessionType
      }
      const uri: string = mediaItem.get('artUri') ?? ''
      const metadata: avSession.AVMetadata = {
        assetId: id,
        title: mediaItem.get('title') ?? '',
        artist: mediaItem.get('artist') ?? '',
        album: mediaItem.get('album') ?? '',
        duration: mediaItem.get('duration') ?? 0,
        skipIntervals: this.fastForwardInterval
      }
      const index = this.queueItems.findIndex(item => item.description?.assetId === id)
      if (index > 0) metadata.previousAssetId = this.queueItems[index - 1].description?.assetId
      if (index >= 0 && index + 1 < this.queueItems.length) {
        metadata.nextAssetId = this.queueItems[index + 1].description?.assetId
      }
      const hasCover = /^(https?|file):\/\//i.test(uri.trim())
      try {
        metadata.mediaImage = hasCover ? uri.trim() : this.defaultCover()
      } catch (error) {
        Log.e(TAG, 'Default cover unavailable: ' + JSON.stringify(error))
      }
      this.avMetadata = metadata
      const session = this.session
      if (session != null) {
        try {
          await session.setAVMetadata(metadata)
        } catch (error) {
          if (!hasCover) throw new Error(JSON.stringify(error))
          metadata.mediaImage = this.defaultCover()
          await session.setAVMetadata(metadata)
        }
        if (favoriteChanged) {
          await session.setAVPlaybackState({ isFavorite: favorite })
        }
        await session.activate()
      }
    } catch (e) {
      Log.e(TAG, "AudioService setMediaItem catch " + JSON.stringify(e))
    }
  }

  async setAVPlaybackState(mediaItem: Map<string, Any>) {
    Log.i(TAG, `aVPlaybackState mediaItem JSON  : ${JSON.stringify(Array.from(mediaItem))}`);
    let aVPlaybackState: avSession.AVPlaybackState = {}
    try {
      let playing: boolean = mediaItem.get('playing')
      if (playing) {
        aVPlaybackState.state = avSession.PlaybackState.PLAYBACK_STATE_PLAY
        //播放完成初始化进度条
      } else {
        aVPlaybackState.state = avSession.PlaybackState.PLAYBACK_STATE_PAUSE
      }

      let updatePosition = mediaItem.get('updatePosition') as number;
      let processingState = mediaItem.get('processingState') as number;
      // 不仅在播放状态下要更新卡片状态条，只要updatePosition有效都需要进行更新
      if (updatePosition != undefined) {
        aVPlaybackState.position = {
          elapsedTime: updatePosition,
          updateTime: new Date().getTime()
        }
        //播放完成初始化进度条
      } else if (processingState == AudioProcessingState.completed) {
        aVPlaybackState.position = {
          elapsedTime: 0,
          updateTime: new Date().getTime()
        }
      }

      // audio_service sends shuffle separately from repeat.
      aVPlaybackState.loopMode = mediaItem.get('shuffleMode') === 1
        ? avSession.LoopMode.LOOP_MODE_SHUFFLE
        : (mediaItem.get('repeatMode') === 1
          ? avSession.LoopMode.LOOP_MODE_SINGLE : avSession.LoopMode.LOOP_MODE_LIST)
      aVPlaybackState.isFavorite = this.isFavorite
      if (mediaItem.has('speed')) {
        let speed: number = mediaItem.get('speed')
        aVPlaybackState.speed = speed
      }
      if (this.session == null && playing) {
        await this.createSession();
      }
      Log.w(TAG, `aVPlaybackState  : ${JSON.stringify(aVPlaybackState)}`);
      await this.session?.setAVPlaybackState(aVPlaybackState)
      await this.session?.activate()
      // Create and activate the media session before requesting background audio.
      if (playing && this.session != null) {
        await this.startContinuousTask()
      } else {
        await this.stopContinuousTask()
      }
    } catch (e) {
      Log.e(TAG, "AudioService setAVPlaybackState catch " + JSON.stringify(e));
    }

  }

  startContinuousTask(): Promise<void> {
    this.wantsContinuousTask = true;
    this.continuousTaskQueue = this.continuousTaskQueue.then(async () => {
      if (this.isStartContinuousTask || !this.wantsContinuousTask) {
        return;
      }
      // Serialize start/stop requests and retry transient failures. Never mark
      // a request active until the system has actually accepted it.
      for (let attempt = 1; attempt <= 3 && this.wantsContinuousTask; attempt++) {
        try {
          let context = this.ability.context;
          let wantAgentInfo: wantAgent.WantAgentInfo = {
            wants: [{
              bundleName: context.abilityInfo.bundleName,
              abilityName: context.abilityInfo.name
            }],
            actionType: wantAgent.OperationType.START_ABILITY,
            requestCode: 0,
            wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
          };
          let agent = await wantAgent.getWantAgent(wantAgentInfo);
          if (!this.wantsContinuousTask) {
            return;
          }
          await backgroundTaskManager.startBackgroundRunning(context,
            backgroundTaskManager.BackgroundMode.AUDIO_PLAYBACK, agent);
          this.isStartContinuousTask = true;
          Log.i(TAG, `Background audio task started (attempt ${attempt}).`);
          return;
        } catch (e) {
          this.isStartContinuousTask = false;
          Log.e(TAG, `Background audio task start failed (attempt ${attempt}): ${JSON.stringify(e)}`);
          if (attempt < 3 && this.wantsContinuousTask) {
            await new Promise<void>((resolve) => { setTimeout(resolve, 1000); });
          }
        }
      }
    }).catch((e: BusinessError) => {
      Log.e(TAG, `Background audio start queue failed: ${JSON.stringify(e)}`);
    });
    return this.continuousTaskQueue;
  }

  stopContinuousTask(): Promise<void> {
    this.wantsContinuousTask = false;
    this.continuousTaskQueue = this.continuousTaskQueue.then(async () => {
      if (!this.isStartContinuousTask) {
        return;
      }
      await backgroundTaskManager.stopBackgroundRunning(this.ability.context);
      this.isStartContinuousTask = false;
      Log.i(TAG, 'Background audio task stopped.');
    }).catch((e: BusinessError) => {
      // Keep active on failure, so a subsequent stop can retry.
      Log.e(TAG, `Background audio task stop failed: ${JSON.stringify(e)}`);
    });
    return this.continuousTaskQueue;
  }

  // 创建session
  async createSession() {
    try {
      this.session = await avSession.createAVSession(this.ability.context, 'SESSION_NAME', this.mediaType);
      await this.session.setAVMetadata(this.avMetadata)
      await this.session.activate()
      //监听事件
      this.setListenerForMesFromController(this.session)
      Log.i(TAG, `session create done : sessionId : ${this.session.sessionId}`);
    } catch (e) {
      Log.i(TAG, "createSession err " + JSON.stringify(e));
    }
  }

  release() {
    try {
      this.session?.deactivate()
      this.session?.destroy()
      this.session = null
      this.stopContinuousTask()
    } catch (e) {
      Log.e(TAG, "sessionCallback play catch " + JSON.stringify(e));
    }
  }

  setListenerForMesFromController(session: avSession.AVSession) {
    session.on('play', () => {
      Log.i(TAG, `on play , do play task`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'play'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback play catch " + JSON.stringify(e));
      }

    });
    session.on('pause', () => {
      Log.i(TAG, `on pause , do pause task`);
      try {
        Log.i(TAG, `on pause , do pause task`);
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'pause'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback pause catch " + JSON.stringify(e));
      }
    });
    session.on('stop', () => {
      Log.i(TAG, `on stop , do stop task`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'stop'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback stop catch " + JSON.stringify(e));
      }
    });
    session.on('playNext', () => {
      Log.i(TAG, `on playNext , do playNext task`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'playNext'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback playNext catch " + JSON.stringify(e));
      }
    });
    session.on('playPrevious', () => {
      Log.i(TAG, `on playPrevious , do playPrevious task`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'playPrevious'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback playPrevious catch " + JSON.stringify(e));
      }
    });
    session.on('fastForward', () => {
      Log.i(TAG, `on fastForward , do fastForward task`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'fastForward'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback fastForward catch " + JSON.stringify(e));
      }
    });
    session.on('rewind', () => {
      Log.i(TAG, `on rewind , do rewind task`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'rewind'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback rewind catch " + JSON.stringify(e));
      }
    });
    session.on('seek', (time) => {
      Log.i(TAG, `on seek , the seek time is ${time}`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'seek', params: time
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback seek catch " + JSON.stringify(e));
      }
    });
    session.on('setSpeed', (speed) => {
      Log.i(TAG, `on setSpeed , the speed is ${speed}`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'setSpeed', params: speed
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback setSpeed catch " + JSON.stringify(e));
      }
    });
    session.on('setLoopMode', (mode) => {
      Log.i(TAG, `on setLoopMode , the loop mode is ${mode}`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'cycleMode'
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback setLoopMode catch " + JSON.stringify(e));
      }
    });
    session.on('toggleFavorite', (assetId) => {
      Log.i(TAG, `on toggleFavorite , the target asset Id is ${assetId}`);
      try {
        if (this.sessionCallback) {
          this.sessionCallback({
            type: 'toggleFavorite', params: assetId
          })
        }
      } catch (e) {
        Log.e(TAG, "sessionCallback toggleFavorite catch " + JSON.stringify(e));
      }
    });
  }
}


export interface ServiceListener {

  // onLoadChildren(): void
  //
  // onLoadItem(): void
  //
  // onSearch(): void
  //
  // onClick(): void
  //
  // onPrepare(): void
  //
  // onPrepareFromMediaId(): void
  //
  // onPrepareFromSearch(): void
  //
  // onPrepareFromUri(): void
  //
  onPlay(): void

  //
  // onPlayFromMediaId(): void
  //
  // onPlayFromSearch(): void
  //
  // onPlayFromUri(): void
  //
  // onSkipToQueueItem(): void
  //
  onPause(): void

  //
  onSkipToNext(): void

  //
  onSkipToPrevious(): void

  //
  onFastForward(): void

  //
  onRewind(): void

  //
  onStop(): void

  //
  onSeekTo(pos: number): void

  //
  // onSetRating(): void

  onPlayerAction(name: string, assetId?: string): void

  //
  // onSetShuffleMode(): void
  //
  // onCustomAction(): void
  //
  // onAddQueueItem(): void
  //
  // onAddQueueItemAt(): void
  //
  // onRemoveQueueItem(): void
  //
  // onRemoveQueueItemAt(): void

  //调整播放速度
  onSetPlaybackSpeed(speed: number): void

  //
  // onSetCaptioningEnabled(): void
  //
  // onSetVolumeTo(): void
  //
  // onAdjustVolume(): void
  //
  // onPlayMediaItem(): void
  //
  // onTaskRemoved(): void
  //
  // onClose(): void
  //
  // onDestroy(): void
}
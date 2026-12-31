/// Complete YoloBox Ultra local network protocol constants.
///
/// Supports both:
/// 1. Official Control / StreamDeck WebSocket API (default port 8889)
/// 2. Web Control WebSocket + HTTP Thumbnail API (default ports 8887 / 8080)
class YoloBoxPorts {
  static const int controlWs = 8889;
  static const int webControlWs = 8887;
  static const int webControlHttp = 8080;
}

class ControlEndpoints {
  static const String subscriber = 'subscriber';
  static const String heartbeat = 'heartbeat';
  static const String test = 'test';
  static const String specification = 'specification';
}

class WebControlEndpoints {
  static const String origin = 'http://web-control.yololiv.com';
  static const String authenticate = '/remote/controller/authenticate';
  static const String postOrder = '/remote/controller/postOrder';
  static const String getDeviceStatus = '/remote/controller/getDeviceStatus';
  static const String getLiveStatus = '/remote/controller/getLiveStatus';
  static const String getDirectorList = '/remote/controller/getDirectorList';
  static const String getMaterialList = '/remote/controller/getMaterialList';
  static const String getMixerList = '/remote/controller/getMixerList';
  static const String heartbeat = '/remote/controller/heartbeat';
  static const String sceneImages = '/remote/controller/images/scenes';
}

class WebControlOrders {
  static const String directorChange = 'order_director_change';
  static const String materialChange = 'order_material_change';
  static const String mixerChange = 'order_mixer_change';
  static const String liveStatus = 'order_live_status';
  static const String tabChange = 'order_tab_change';
}

class YoloGroups {
  static const String videoSource = 'VIDEO SOURCE';
  static const String overlay = 'Overlay';
  static const String liveStreaming = 'Live Streaming';
  static const String recording = 'Recording';
  static const String liveStream = 'LiveStream';
  static const String preview = 'Preview';
  static const String transitions = 'Transitions';
  static const String replay = 'Replay';
  static const String autoFunction = 'AUTO FUNCTION';
  static const String audio = 'Audio';
  static const String backgroundMusic = 'Background Music';
  static const String localVideo = 'Local Video';
  static const String scoreboard = 'SCOREBOARD';
  static const String comment = 'COMMENT';
  static const String menu = 'Menu';
  static const String ptz = 'PTZ';
}

class YoloProps {
  // Video Sources (1..10)
  static String source(int index) => 'preview_source_$index';

  // Overlays (1..10)
  static String overlay(int index) => 'Overlay_$index';

  // Stream & Record
  static const String liveState = 'live_state';
  static const String recordState = 'record_state';
  static const String previewMode = 'preview_mode'; // Program Max
  static const String pgmOut1 = 'pgm_toggle';
  static const String pgmOut2 = 'pgm_toggle_two';

  // Director Mode
  static const String previewToProgram = 'preview_to_program';
  static const String directorTransitionMethod = 'transition_ptp_type';
  static const String switchMethod = 'transition_ptp_dir';

  // Transitions
  static const String ftb = 'fbk_toggle';
  static const String transitionDuration = 'transitions_duration';
  static const String transitionMethod = 'transitions_type';

  // Replay
  static const String replayState = 'replay_state';
  static const String replayCapture = 'replay_capture';
  static const String playLast = 'play_last';
  static const String markReplay = 'mark_replay';

  // Auto Switch & VFA
  static const String autoSwitch = 'AUTOSWITCH';
  static const String vfa = 'VFA';

  // Audio
  static const String audioFade = 'audio_fade';
  static const String programAudio = 'program_state';
  static const String pgmVolumePlus = 'PGM_VOLUME_PLUS';
  static const String pgmVolumeReduce = 'PGM_VOLUME_REDUCE';
  static const String monitorVolumePlus = 'MONITOR_VOLUME_PLUS';
  static const String monitorVolumeReduce = 'MONITOR_VOLUME_REDUCE';

  // Background Music (BGM)
  static const String bgmPlayMode = 'play_mode';
  static const String bgmPlayStatus = 'play_status';
  static const String bgmNextSong = 'next_song';
  static const String bgmPrevSong = 'prev_song';
  static const String bgmVolumePlus = 'bgm_plus';
  static const String bgmVolumeMinus = 'bgm_minus';

  // Local Video / PDF / Image
  static const String localVideo = 'local_video';
  static const String pdfMode = 'pdf_mode'; // 1 = next, 0 = prev
  static const String imagesNext = 'images_next';
  static const String imagesLast = 'images_last';

  // Scoreboard
  static const String scoreboardState = 'scoreboard_state';
  static const String scoreTimeState = 'scoretime_state';
  static const String timeStartPause = 'time_state';

  static const String homePlus1 = 'home_Score_Plus1';
  static const String homePlus2 = 'home_Score_Plus2';
  static const String homePlus3 = 'home_Score_Plus3';
  static const String homeMinus1 = 'home_Score_Minus1';
  static const String homeMinus2 = 'home_Score_Minus2';
  static const String homeMinus3 = 'home_Score_Minus3';

  static const String awayPlus1 = 'away_Score_Plus1';
  static const String awayPlus2 = 'away_Score_Plus2';
  static const String awayPlus3 = 'away_Score_Plus3';
  static const String awayMinus1 = 'away_Score_Minus1';
  static const String awayMinus2 = 'away_Score_Minus2';
  static const String awayMinus3 = 'away_Score_Minus3';

  // Comments
  static const String featureComment = 'FEATURE_TO_COMMENT';
  static const String hideComment = 'HIDE_THE_COMMENT';

  // Device UI Tab Switch
  static const String menuSwitch = 'menu_switch';

  // PTZ Positions (1..5)
  static String ptzPosition(int index) => 'ptz_set_position_$index';
}

class YoloLabels {
  static const List<String> hdmiOutModes = [
    'Program',
    'Multiview',
    'Custom',
    'Mirror',
  ];

  static const List<String> directorTransitionMethods = [
    'Cut',
    'Fade',
    'Wipe',
  ];

  static const List<String> switchMethods = [
    'PVW → PGM',
    'Direct Cut',
  ];

  static const List<String> transitionDurations = [
    '0.2s',
    '0.5s',
    '0.8s',
    '1.0s',
    '1.5s',
    '2.0s',
  ];

  static const List<String> transitionEffects = [
    'Cut',
    'Fade',
    'Wipe',
    'Dir. Wipe',
    'Translation',
    'Window Slice',
    'Simple Zoom',
    'Cross Zoom',
    'Squeeze',
    'Flip Page',
    'Cube',
  ];

  static const List<String> bgmPlayModes = [
    'Loop All',
    'Repeat One',
    'Shuffle',
    'Sequential',
  ];

  static const Map<int, String> deviceTabs = {
    1: 'Audio Mixer',
    2: 'Overlays',
    3: 'Comments',
    4: 'BGM Music',
    5: 'Scoreboard',
    6: 'Transitions',
  };
}

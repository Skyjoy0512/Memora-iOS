"""Structural guards for the B — Flow motion and DEBUG-only Motion Lab."""
from pathlib import Path
import unittest

APP = Path(__file__).resolve().parents[2] / 'App'


def text(name):
    return (APP / name).read_text()


class IntelligenceMotionPresentationChecks(unittest.TestCase):
    def test_feature_is_enabled_on_ask_ai_and_keeps_plain_fallback(self):
        flags = text('FeatureFlags.swift')
        self.assertIn('static let isIntelligenceMotionEnabled = true', flags)
        root = text('RootTabView.swift')
        self.assertIn('@State private var intelligenceMotion = IntelligenceMotionController()', root)
        self.assertIn('onOpenSidebar: openSidebar, intelligenceMotion: intelligenceMotion', root)
        self.assertIn('protectsStatusBar: !showsAskAIStatusBarMotion && !isShowingMeetingDetail', root)
        self.assertIn('FeatureFlags.isIntelligenceMotionEnabled\n      && model.selectedTab == .askAI\n      && intelligenceMotion.isEffectRunning\n      && !model.hasBlockingRootPresentation\n      && !reduceTransparency\n      && thermalState != .critical', root)
        self.assertIn('.background(MemoraPalette.background)\n  }\n\n  /// The root status-bar cover', root)
        sidebar = text('SidebarContainer.swift')
        self.assertIn('var protectsStatusBar = true', sidebar)
        self.assertIn('if protectsStatusBar {', sidebar)
        search = text('SearchView.swift')
        self.assertIn('var intelligenceMotion: IntelligenceMotionController', search)
        self.assertIn('if FeatureFlags.isIntelligenceMotionEnabled {', search)
        self.assertIn('IntelligenceMotionBackdrop(', search)
        self.assertIn('activity: model.askAIIntelligenceActivity', search)
        self.assertIn('isVisible: isIntelligenceMotionVisible', search)
        self.assertIn('model.selectedTab == .askAI && !model.hasBlockingRootPresentation', search)
        self.assertIn('&& !isSearchSheetPresented && !isHistoryPresented', search)
        resolver = text('MemoraModel+IntelligenceMotion.swift')
        for flag in ('isToolsPresented', 'isSettingsPresented', 'isAuthPresented', 'isPaywallPresented',
                     'isCapturePresented', 'isCaptureSourcePresented', 'isOnlineMeetingCapturePresented',
                     'isSourceAddPresented', 'sourceAddProjectID != nil', 'isFileCreationPresented',
                     'isAddTaskPresented', 'isTeamCreationPresented', 'isTeamJoinPresented',
                     'isCallSetupPresented', 'isDialerPresented', 'activeCall != nil',
                     'isInlineEditing', 'isRestoring'):
            self.assertIn(flag, resolver, flag)
        self.assertIn('} else {\n          MemoraPalette.background\n        }', search)
        # Production fixture hooks for verifying the real Ask AI background are DEBUG-only.
        preview = text('ContentView.swift')
        self.assertIn('case "askai-motion-thinking":', preview)
        self.assertIn('case "askai-motion-streaming":', preview)
        self.assertIn('model.conversationPersistenceReady = false', preview)
        self.assertIn('model.conversationPersistenceReady = wasReady', preview)

    def test_motion_lab_is_debug_only_and_uses_real_ask_ai_components(self):
        for name in ('IntelligenceMotionLab.swift', 'IntelligenceMotionLabConversation.swift',
                     'IntelligenceMotionLabInspector.swift', 'IntelligenceMotionLabSliderRow.swift',
                     'IntelligenceMotionJSONView.swift', 'IntelligenceMotionLabStage.swift'):
            source = text(name)
            self.assertTrue(source.startswith('#if DEBUG\n'), name)
            self.assertTrue(source.rstrip().endswith('#endif'), name)
        gallery = text('StateGalleryView.swift')
        self.assertIn('IntelligenceMotionLab()', gallery)
        self.assertIn('fullScreenCover(isPresented: $isIntelligenceMotionLabPresented)', gallery)
        self.assertTrue(gallery.startswith('#if DEBUG\n'))
        preview = text('IntelligenceMotionLabConversation.swift')
        for component in ('AskAIHeader(', 'AIMessageView(', 'AIComposerBar(',
                          'MemoraPalette.background', 'IntelligenceMotionBackdrop('):
            self.assertIn(component, preview)
        self.assertNotIn('SearchView(', preview)
        self.assertNotIn('sendAIChat(', preview)

    def test_metal_shader_is_oklab_premultiplied_and_static_dither(self):
        shader = text('IntelligenceMotionShader.metal')
        self.assertIn('[[ stitchable ]] half4 intelligenceFlow(', shader)
        self.assertIn('imOklabToLinear', shader)
        self.assertIn('imLinearToSRGB', shader)
        self.assertIn('imValueNoise', shader)
        self.assertIn('exp(-0.5 * q)', shader)
        self.assertIn('premultiplied + base.rgb * (1.0 - coverage)', shader)
        self.assertIn('float2 pixel = floor(position * scale);', shader)
        self.assertIn('float dither = imHash21(pixel) + imHash21(pixel + float2(17.0, 31.0)) - 1.0;', shader)
        self.assertIn('float ditherStrength = p2.w * smoothstep(0.0, 0.08, coverage);', shader)
        self.assertIn('srgb += dither * (ditherStrength * (0.85 / 255.0));', shader)
        self.assertNotIn('texture2d', shader)
        self.assertNotIn('sample(', shader)

    def test_no_cheap_gradient_presets_or_permanent_production_loops(self):
        production = ''.join(text(name) for name in (
            'IntelligenceMotionBackdrop.swift', 'IntelligenceMotionView.swift',
            'IntelligenceMotionController.swift', 'IntelligenceMotionTimeline.swift',
            'IntelligenceMotionShader.metal', 'IntelligenceMotionConfiguration.swift',
            'IntelligenceMotionColorMath.swift', 'IntelligenceMotionShaderPalette.swift',
            'IntelligenceMotionActivity.swift'))
        for forbidden in ('AngularGradient', 'RadialGradient', 'LinearGradient',
                          'repeatForever', 'CADisplayLink', 'layerEffect',
                          'drawingGroup', 'MTKView', 'Timer.scheduledTimer',
                          'scaleEffect', '.blur(', 'Canvas('):
            self.assertNotIn(forbidden, production, forbidden)
        self.assertNotIn('UIApplication.shared.applicationState', production)
        self.assertNotIn('systemImage', production)

        view = text('IntelligenceMotionView.swift')
        self.assertIn('let shouldRender = controller.isEffectRunning && isVisible && scenePhase == .active\n        && !reduceMotion && !reduceTransparency && thermalState != .critical', view)
        self.assertIn('TimelineView(.animation(minimumInterval: effectiveInterval, paused: false))', view)
        self.assertIn('} else {\n        MemoraPalette.background\n      }', view)
        self.assertIn('let isConstrained = isLowPowerMode || thermalState == .serious || thermalState == .critical', view)
        self.assertIn('let fps = isConstrained ? min(selected, 30) : selected', view)
        self.assertIn('thermalStateDidChangeNotification', view)
        self.assertIn('accessibilityReduceTransparency', view)
        self.assertIn('shader.dithersColor = false', view)
        self.assertIn('colorEffect(shader)', view)
        self.assertNotIn('Task.sleep', view)
        self.assertNotIn('withAnimation', view)
        backdrop = text('IntelligenceMotionBackdrop.swift')
        self.assertIn('proxy.size.height * scheme.verticalExtent', backdrop)
        self.assertIn('if reduceMotion {\n      controller.apply(.idle)', backdrop)
        self.assertIn('ignoresSafeArea()', backdrop)
        self.assertIn('.allowsHitTesting(false)', backdrop)
        self.assertIn('.accessibilityHidden(true)', backdrop)

    def test_controller_cancels_tasks_and_preserves_continuity(self):
        controller = text('IntelligenceMotionController.swift')
        for marker in ('timeline.shift(by: delta)', 'exitTask?.cancel()', 'exitTask = nil',
                       'isEffectRunning = false', 'currentActivity = .idle',
                       'timeline.retargetStreaming(configuration: updated, at: evaluation)',
                       'if abs(updated.motionSpeed - oldSpeed) > 0.000_001',
                       'guard !isPreviewPaused, timeline.phase == .exiting, let exitEnd = timeline.exitEnd',
                       'Task.sleep(for: .seconds(remaining))'):
            self.assertIn(marker, controller)
        self.assertNotIn('Timer', controller)
        self.assertNotIn('CADisplayLink', controller)
        timeline = text('IntelligenceMotionTimeline.swift')
        for marker in ('case .entering:', 'case .exiting:', 'case .streaming:',
                       'currentSpread, to: currentSpread', 'startEntering(target: target',
                       'resetToIdle()', 'if phase == .entering && currentIntensity <= 0.0005'):
            self.assertIn(marker, timeline)

    def test_processing_state_uses_real_message_and_tool_state(self):
        resolver = text('MemoraModel+IntelligenceMotion.swift')
        self.assertIn('reply.isThinking', resolver)
        self.assertIn('pendingAgentApproval?.messageID == reply.id', resolver)
        self.assertIn('pendingAgentQuestions?.messageID == reply.id', resolver)
        self.assertIn('report.status == .writing ? .streaming : .toolExecution', resolver)
        self.assertIn('reply.agentSteps.contains(where: { $0.state == .running })', resolver)
        self.assertIn('reply.text.isEmpty ? .thinking : .streaming', resolver)
        self.assertIn('case .thinking, .toolExecution: .thinking', resolver)
        self.assertIn('case .streaming, .waitingForInput: .streaming', resolver)

    def test_lab_exposes_required_controls_and_json_roundtrip(self):
        inspector = text('IntelligenceMotionLabInspector.swift')
        for label in ('動作速度', '色の強さ', '彩度', '輝度', 'コントラスト',
                      '縦方向の広がり', '左右の分布', '色の中心位置', '拡散',
                      'ドメインワープ', 'ディザリング', '開始時間', '終了時間',
                      'ストリーミング時の強さ', '30fps', '60fps', 'Light', 'Dark',
                      'Play', 'Pause', 'Restart', 'Thinking開始', 'Streaming開始',
                      'Thinking終了', 'キャンセル', '初期値に戻す', 'JSONの出力と復元'):
            self.assertIn(label, inspector, label)
        lab = text('IntelligenceMotionLab.swift')
        for action in ('controller.apply(.thinking)', 'controller.apply(.streaming)',
                       'controller.apply(.idle)', 'controller.restart()',
                       'controller.pause()', 'controller.resume()'):
            self.assertIn(action, lab)
        json_view = text('IntelligenceMotionJSONView.swift')
        for marker in ('controller.configuration.jsonString()', 'IntelligenceMotionConfiguration.decode(json: importText)',
                       'ShareLink(item: exportText)', 'UIPasteboard.general.string', 'JSONを適用'):
            self.assertIn(marker, json_view)

    def test_default_palette_starting_values_and_independent_schemes(self):
        config = text('IntelligenceMotionConfiguration.swift')
        for hex_value in ('#699CF5', '#AB91E6', '#82CAE3', '#EDB8C2',
                          '#214299', '#57338C', '#1F667D', '#75384F'):
            self.assertIn(hex_value, config)
        self.assertIn('var light = Scheme()', config)
        self.assertIn('static let standardDarkScheme = Scheme(', config)
        self.assertIn('var dark = IntelligenceMotionConfiguration.standardDarkScheme', config)
        self.assertIn('entryDuration = 0.6', config)
        self.assertIn('exitDuration = 0.9', config)
        self.assertIn('streamingIntensity = 0.38', config)
        self.assertIn('frameRate = FrameRate.sixty', config)
        math = text('IntelligenceMotionColorMath.swift')
        self.assertIn('linearToOKLab', math)
        self.assertIn('linearFromOKLab', math)
        self.assertIn('fieldWeights', text('IntelligenceMotionShaderPalette.swift'))

    def test_no_preview_macros_in_new_swift_files(self):
        for path in APP.glob('IntelligenceMotion*.swift'):
            self.assertNotIn('#Preview', path.read_text(), path.name)
            self.assertNotIn('PreviewProvider', path.read_text(), path.name)


if __name__ == '__main__':
    unittest.main()

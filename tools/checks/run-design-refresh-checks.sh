#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
python3 -B tools/checks/run-ui-interaction-checks.py
python3 tools/checks/test_design_tokens.py
python3 tools/checks/test_design_consistency.py
python3 -B tools/checks/test_visual_regression.py
python3 tools/checks/dark_control_contrast.py
python3 tools/checks/test_weekly_report_removed.py
python3 tools/checks/test_undo_and_confirmation.py
python3 tools/checks/test_polish_regressions.py
python3 tools/checks/test_settings_presentation.py
python3 -B tools/checks/test_lucide_icons.py
python3 tools/checks/test_experience_presentation.py
python3 -B tools/checks/pricing-scenarios.py --check
python3 -B tools/checks/run-sample-preview-checks.py
python3 tools/checks/test_chat_surface_presentation.py
python3 tools/checks/test_folder_overview_presentation.py
python3 tools/checks/test_folder_icons_and_source_logos.py
python3 -B tools/checks/test_detail_presentation.py
python3 -B tools/checks/test_intelligence_motion_presentation.py
python3 -B tools/checks/test_waiting_audio_presentation.py
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-design-checks.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -D DEBUG Shared/MemoraIcon.swift App/SettingsCategory.swift App/MemoraIconMetrics.swift \
  tools/checks/SettingsNavigationChecks.swift -o "$check_dir/settings-navigation"
"$check_dir/settings-navigation"
swiftc App/AIPluginMenuCopy.swift tools/checks/AIPluginMenuCopyChecks.swift -o "$check_dir/plugin-menu-copy"
"$check_dir/plugin-menu-copy"
swiftc App/ProjectCitation.swift App/ProjectMentionSelection.swift App/AIPlugin.swift \
  App/MemoraSkill.swift App/MemoraSkill+Business.swift App/MemoraSkill+Workflows.swift App/MemoraSkill+Breadth.swift App/MemoraModel+ProjectMentions.swift \
  tools/checks/ProjectMentionChecks.swift -o "$check_dir/project-mentions"
"$check_dir/project-mentions"
swiftc App/MemoraFormat.swift App/SpeakerIdentificationStatus.swift App/TranscriptSegment.swift \
  App/TranscriptTimeMetrics.swift tools/checks/TranscriptTimeMetricsChecks.swift -o "$check_dir/transcript-time"
"$check_dir/transcript-time"
swiftc -O -swift-version 6 App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift \
  App/TranscriptActiveSegmentIndex.swift App/TranscriptActiveSegmentIndexCache.swift \
  tools/checks/TranscriptActiveSegmentChecks.swift -o "$check_dir/transcript-active"
"$check_dir/transcript-active"
swiftc -O -swift-version 6 App/SidebarDrawerMotion.swift tools/checks/SidebarDrawerMotionChecks.swift -o "$check_dir/sidebar-motion"
"$check_dir/sidebar-motion"
swiftc App/RootTabScrollCollapse.swift tools/checks/RootTabScrollCollapseChecks.swift -o "$check_dir/root-tab-scroll"
"$check_dir/root-tab-scroll"
swiftc -parse-as-library App/IntelligenceMotionConfiguration.swift App/IntelligenceMotionActivity.swift \
  App/IntelligenceMotionColorMath.swift App/IntelligenceMotionShaderPalette.swift App/IntelligenceMotionTimeline.swift \
  App/IntelligenceMotionController.swift tools/checks/IntelligenceMotionChecks.swift -o "$check_dir/intelligence-motion"
"$check_dir/intelligence-motion"
bash tools/checks/run-answer-presentation-checks.sh
bash tools/checks/run-motion-loading-checks.sh

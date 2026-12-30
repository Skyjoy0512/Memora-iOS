#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-speaker-voice.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -parse-as-library App/SpeakerVoice.swift App/KnownVoiceMatcher.swift App/SpeakerProfile.swift App/VoiceQualityMetadata.swift \
  App/SpeakerEmbeddingMath.swift App/SpeakerInterval.swift App/SpeakerAnalysisResult.swift App/SpeakerTranscriptAligner.swift \
  App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift \
  tools/checks/SpeakerVoiceChecks.swift -o "$check_dir/speaker-voice"
"$check_dir/speaker-voice"

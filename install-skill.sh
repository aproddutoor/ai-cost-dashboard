#!/bin/bash
set -e

SKILL_NAME="ai-cost-dashboard"
SKILL_DIR="$HOME/.snowflake/cortex/skills/$SKILL_NAME"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$SKILL_DIR/setup-deploy"
mkdir -p "$SKILL_DIR/analyze-report"

cp "$SCRIPT_DIR/skills/$SKILL_NAME/SKILL.md" "$SKILL_DIR/SKILL.md"
cp "$SCRIPT_DIR/skills/$SKILL_NAME/setup-deploy/SKILL.md" "$SKILL_DIR/setup-deploy/SKILL.md"
cp "$SCRIPT_DIR/skills/$SKILL_NAME/analyze-report/SKILL.md" "$SKILL_DIR/analyze-report/SKILL.md"

echo "Skill installed: invoke with 'ai cost dashboard' in any CoCo session"

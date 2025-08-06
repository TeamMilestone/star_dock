#!/bin/bash
# Asterisk Docker 빠른 설치 스크립트
# 생성일: 2025-08-06

set -e

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# 스크립트 디렉토리
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "🚀 Asterisk Docker 빠른 설치 스크립트"
echo "=================================="
echo ""

# Ruby 확인
if ! command -v ruby &> /dev/null; then
    log_error "Ruby가 설치되지 않았습니다."
    echo "설치 명령어:"
    echo "  Ubuntu/Debian: sudo apt-get update && sudo apt-get install -y ruby"
    echo "  CentOS/RHEL: sudo yum install -y ruby"
    exit 1
fi

# Docker 확인
if ! command -v docker &> /dev/null; then
    log_error "Docker가 설치되지 않았습니다."
    echo "Docker 설치: https://docs.docker.com/get-docker/"
    exit 1
fi

# 실행 권한 부여
chmod +x "$SCRIPT_DIR/manage_asterisk.sh"
chmod +x "$SCRIPT_DIR/asterisk_manager.rb"

log_success "권한 설정 완료"

# 현재 설정이 있는지 확인
if [ -d "$SCRIPT_DIR/asterisk-docker" ]; then
    log_warning "기존 Asterisk Docker 설정이 발견되었습니다."
    echo ""
    echo "선택하세요:"
    echo "1) 기존 설정 백업 후 새로 설치"
    echo "2) 기존 설정 유지하고 관리 스크립트만 실행"
    echo "3) 종료"
    echo ""
    read -p "선택 [1-3]: " choice
    
    case $choice in
        1)
            log_info "기존 설정을 백업하고 새로 설치합니다..."
            ruby "$SCRIPT_DIR/asterisk_manager.rb" install
            ;;
        2)
            log_info "관리 스크립트를 실행합니다..."
            exec "$SCRIPT_DIR/manage_asterisk.sh"
            ;;
        3)
            log_info "종료합니다."
            exit 0
            ;;
        *)
            log_error "잘못된 선택"
            exit 1
            ;;
    esac
else
    log_info "새로운 Asterisk Docker 설치를 시작합니다..."
    ruby "$SCRIPT_DIR/asterisk_manager.rb" install
fi

log_success "설치 완료!"
echo ""
echo "🎉 Asterisk Docker가 성공적으로 설치되었습니다!"
echo ""
echo "다음 명령어로 관리할 수 있습니다:"
echo "  ./manage_asterisk.sh    # 관리 메뉴"
echo "  ./asterisk_manager.rb   # Ruby 스크립트 직접 실행"
echo ""
echo "설정된 내선번호:"
echo "  100: pass100!"
echo "  101: pass101!"
echo "  102: test102"
echo "  6: password6"
echo "  900: ht810fxs900"
echo "  901: ht810fxs901"
echo "  fxo1: aaabbb111 (HT813 FXO)"
echo ""
echo "PSTN IVR: 024573634 → '팀마일스톤입니다' → DTMF 라우팅"
echo ""

# 관리 스크립트 실행 여부 확인
echo "지금 관리 스크립트를 실행하시겠습니까? [Y/n]"
read -r response
if [[ ! "$response" =~ ^[Nn]$ ]]; then
    exec "$SCRIPT_DIR/manage_asterisk.sh"
fi
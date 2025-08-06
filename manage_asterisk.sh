#!/bin/bash
# Asterisk Docker 관리 스크립트
# 생성일: 2025-08-06

set -e  # 에러 발생 시 즉시 종료

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUBY_SCRIPT="$SCRIPT_DIR/asterisk_manager.rb"
CONFIG_FILE="$SCRIPT_DIR/asterisk_config.yml"

# 색상 코드
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[0;37m'
NC='\033[0m' # No Color

# 로그 함수들
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_header() {
    echo -e "${PURPLE}$1${NC}"
}

# 필수 요소 확인 함수
check_requirements() {
    log_info "필수 요소 확인 중..."

    # Ruby 확인
    if ! command -v ruby &> /dev/null; then
        log_error "Ruby가 설치되지 않음"
        echo "Ubuntu/Debian: sudo apt-get install ruby"
        echo "CentOS/RHEL: sudo yum install ruby"
        exit 1
    fi

    # Docker 확인
    if ! command -v docker &> /dev/null; then
        log_error "Docker가 설치되지 않음"
        echo "Docker 설치: https://docs.docker.com/get-docker/"
        exit 1
    fi

    # Docker Compose 확인
    if ! docker compose version &> /dev/null; then
        log_error "Docker Compose가 설치되지 않음 (docker compose 명령어 필요)"
        exit 1
    fi

    # Ruby 스크립트 확인
    if [ ! -f "$RUBY_SCRIPT" ]; then
        log_error "Ruby 스크립트를 찾을 수 없음: $RUBY_SCRIPT"
        exit 1
    fi

    # 설정 파일 확인
    if [ ! -f "$CONFIG_FILE" ]; then
        log_warning "설정 파일이 없음: $CONFIG_FILE"
        log_info "기본 설정 파일이 Ruby 스크립트 실행 시 생성됩니다."
    fi

    log_success "필수 요소 확인 완료"
}

# 권한 확인 함수
check_permissions() {
    log_info "권한 확인 중..."

    # Docker 그룹 확인
    if ! groups | grep -q docker; then
        log_warning "현재 사용자가 docker 그룹에 속하지 않음"
        echo "다음 명령어로 docker 그룹에 추가하고 로그아웃 후 재로그인하세요:"
        echo "sudo usermod -aG docker \$USER"
        echo ""
        echo "임시로 sudo를 사용하여 계속 진행하시겠습니까? [y/N]"
        read -r response
        if [[ "$response" =~ ^[Yy]$ ]]; then
            USE_SUDO=true
            log_warning "sudo 사용 모드로 진행"
        else
            exit 1
        fi
    fi

    log_success "권한 확인 완료"
}

# Docker 상태 확인 함수
check_docker_status() {
    log_info "Docker 상태 확인 중..."

    if ! docker info &> /dev/null; then
        log_error "Docker 데몬이 실행되지 않음"
        echo "Docker 시작: sudo systemctl start docker"
        exit 1
    fi

    log_success "Docker 정상 실행 중"
}

# 현재 Asterisk 상태 표시 함수
show_current_status() {
    log_header "=== 현재 Asterisk 상태 ==="
    
    # 실행 중인 컨테이너 확인
    echo -e "${CYAN}실행 중인 Asterisk 컨테이너:${NC}"
    docker ps --filter "name=asterisk" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" || echo "없음"
    
    echo ""
    echo -e "${CYAN}모든 Asterisk 컨테이너:${NC}"
    docker ps -a --filter "name=asterisk" --format "table {{.Names}}\t{{.Status}}\t{{.CreatedAt}}" || echo "없음"
    
    echo ""
    echo -e "${CYAN}Asterisk 이미지:${NC}"
    docker images --filter "reference=*asterisk*" --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}" || echo "없음"
    
    echo ""
}

# 백업 목록 표시 함수
show_backups() {
    log_header "=== 백업 목록 ==="
    ruby "$RUBY_SCRIPT" list
    echo ""
}

# 메뉴 표시 함수
show_menu() {
    log_header "=== Asterisk Docker 관리 메뉴 ==="
    echo "1) 🚀 전체 설치 (기존 환경 백업 후 새로 설치)"
    echo "2) 💾 현재 설정 백업"
    echo "3) 📦 백업에서 복구"
    echo "4) 📋 백업 목록 보기"
    echo "5) 🧪 설정 테스트"
    echo "6) 🧹 오래된 백업 정리"
    echo "7) 📊 현재 상태 보기"
    echo "8) 🔧 Docker 컨테이너 관리"
    echo "9) 📝 설정 파일 편집"
    echo "0) 🚪 종료"
    echo ""
}

# Docker 컨테이너 관리 메뉴
manage_container() {
    log_header "=== Docker 컨테이너 관리 ==="
    echo "1) 컨테이너 시작"
    echo "2) 컨테이너 중지"
    echo "3) 컨테이너 재시작"
    echo "4) 컨테이너 로그 보기"
    echo "5) 컨테이너 쉘 접속"
    echo "6) Asterisk 콘솔 접속"
    echo "0) 메인 메뉴로 돌아가기"
    echo ""

    read -p "선택하세요 [0-6]: " choice

    case $choice in
        1)
            log_info "컨테이너 시작 중..."
            cd "$(dirname "$RUBY_SCRIPT")/asterisk-docker" && docker compose up -d
            ;;
        2)
            log_info "컨테이너 중지 중..."
            cd "$(dirname "$RUBY_SCRIPT")/asterisk-docker" && docker compose down
            ;;
        3)
            log_info "컨테이너 재시작 중..."
            cd "$(dirname "$RUBY_SCRIPT")/asterisk-docker" && docker compose restart
            ;;
        4)
            log_info "컨테이너 로그 보기 (Ctrl+C로 종료)"
            docker logs -f asterisk-pbx 2>/dev/null || echo "컨테이너가 실행되지 않음"
            ;;
        5)
            log_info "컨테이너 쉘 접속 (exit로 종료)"
            docker exec -it asterisk-pbx /bin/sh 2>/dev/null || echo "컨테이너가 실행되지 않음"
            ;;
        6)
            log_info "Asterisk 콘솔 접속 (exit로 종료)"
            docker exec -it asterisk-pbx asterisk -r 2>/dev/null || echo "Asterisk가 실행되지 않음"
            ;;
        0)
            return
            ;;
        *)
            log_error "잘못된 선택"
            ;;
    esac

    echo ""
    read -p "계속하려면 Enter를 누르세요..."
}

# 백업 복구 함수
restore_backup() {
    show_backups
    
    echo "백업 경로를 입력하세요 (전체 경로):"
    read -r backup_path
    
    if [ -z "$backup_path" ]; then
        log_error "백업 경로가 입력되지 않음"
        return
    fi
    
    if [ ! -d "$backup_path" ]; then
        log_error "백업 경로가 존재하지 않음: $backup_path"
        return
    fi
    
    log_warning "현재 환경을 백업하고 선택한 백업으로 복구합니다."
    echo "계속하시겠습니까? [y/N]"
    read -r response
    
    if [[ "$response" =~ ^[Yy]$ ]]; then
        ruby "$RUBY_SCRIPT" restore "$backup_path"
    else
        log_info "복구 취소됨"
    fi
}

# 확인 메시지 함수
confirm_action() {
    local message="$1"
    local default="${2:-N}"
    
    if [ "$default" = "Y" ]; then
        echo -n "$message [Y/n]: "
    else
        echo -n "$message [y/N]: "
    fi
    
    read -r response
    
    if [ "$default" = "Y" ]; then
        [[ ! "$response" =~ ^[Nn]$ ]]
    else
        [[ "$response" =~ ^[Yy]$ ]]
    fi
}

# 메인 실행 함수
main() {
    log_header "Asterisk Docker 관리 스크립트 v1.0"
    echo "작성일: 2025-08-06"
    echo ""

    # 필수 요소 확인
    check_requirements
    check_permissions
    check_docker_status
    
    while true; do
        show_current_status
        show_menu
        
        read -p "메뉴를 선택하세요 [0-9]: " choice
        echo ""
        
        case $choice in
            1)
                if confirm_action "🚀 전체 설치를 진행하시겠습니까? (기존 환경은 백업됩니다)"; then
                    log_info "전체 설치 시작..."
                    ruby "$RUBY_SCRIPT" install
                    log_success "설치 완료!"
                else
                    log_info "설치 취소됨"
                fi
                ;;
            2)
                log_info "현재 설정 백업 중..."
                ruby "$RUBY_SCRIPT" backup
                log_success "백업 완료!"
                ;;
            3)
                restore_backup
                ;;
            4)
                show_backups
                ;;
            5)
                log_info "설정 테스트 중..."
                ruby "$RUBY_SCRIPT" test
                ;;
            6)
                if confirm_action "🧹 오래된 백업을 정리하시겠습니까?"; then
                    ruby "$RUBY_SCRIPT" cleanup
                    log_success "백업 정리 완료!"
                else
                    log_info "정리 취소됨"
                fi
                ;;
            7)
                show_current_status
                ;;
            8)
                manage_container
                ;;
            9)
                log_info "설정 파일 편집: $CONFIG_FILE"
                ${EDITOR:-nano} "$CONFIG_FILE"
                ;;
            0)
                log_info "종료합니다."
                exit 0
                ;;
            *)
                log_error "잘못된 선택: $choice"
                ;;
        esac
        
        echo ""
        read -p "계속하려면 Enter를 누르세요..."
        echo ""
    done
}

# 스크립트 직접 실행 시
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
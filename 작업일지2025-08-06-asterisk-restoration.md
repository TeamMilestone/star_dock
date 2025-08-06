# Asterisk PBX 시스템 완전 복구 작업일지

**작업 날짜**: 2025년 8월 6일  
**작업자**: Claude AI  
**작업 시간**: 약 3시간  

## 🎯 작업 목표
- 이전 세션에서 중단된 Asterisk 시스템 완전 복구
- 모든 내선번호(100, 101, 102, 6, 900, 901) 정상 동작 확인
- PSTN IVR 시스템 복구 및 테스트

## 📋 초기 상황
- 이전 세션에서 Ubuntu 22.04 저장소를 통한 Asterisk 18 설치 진행 중이었음
- 패키지 충돌 및 다운그레이드 문제로 설치 실패
- 101@home4u.team-milestone.click 계정만 Docker에서 작동 중
- 전체 백업 설정 복구 필요

## 🔧 수행된 작업

### 1. apt 설치 Asterisk 완전 제거
```bash
# Asterisk 서비스 중지 및 패키지 제거
sudo systemctl stop asterisk
sudo systemctl disable asterisk
sudo apt-get purge -y asterisk asterisk-*
sudo apt-get autoremove -y

# 설정 파일 완전 삭제
sudo rm -rf /etc/asterisk
sudo rm -rf /var/log/asterisk
sudo rm -rf /var/spool/asterisk
sudo rm -rf /var/lib/asterisk
sudo rm -rf /var/run/asterisk
```

### 2. Docker 환경 재구성
```bash
# 기존 Docker 환경 정리
cd /home/deploy
rm -rf asterisk-docker
mkdir -p asterisk-docker/{config,sounds,logs}
cd asterisk-docker

# docker-compose.yml 생성 (Alpine Linux 기반)
```

**Docker 설정**:
- **Base Image**: `alpine:latest`
- **Asterisk Version**: 20.11.1 (최신 버전)
- **Container Name**: asterisk18
- **Network Mode**: host (NAT 문제 해결)

### 3. 최소 설정으로 101 계정 테스트
**pjsip.conf** 초기 설정:
```ini
[global]
type=global
max_forwards=70
user_agent=Asterisk PBX
default_realm=asterisk

[transport-udp]
type=transport
protocol=udp
bind=0.0.0.0:5060
external_media_address=home4u.team-milestone.click
external_signaling_address=home4u.team-milestone.click

# 101 계정 - 동일한 섹션명 패턴 사용
[101]
type=endpoint
context=default
disallow=all
allow=ulaw,alaw
auth=101
aors=101
direct_media=no
trust_id_inbound=yes
send_pai=yes
rtp_symmetric=yes
force_rport=yes
rewrite_contact=yes

[101]
type=auth
auth_type=userpass
username=101
password=pass101!

[101]
type=aor
max_contacts=5
remove_existing=yes
qualify_frequency=60
```

### 4. Asterisk 버전 업그레이드
- **이전**: Asterisk 18.24.3
- **이후**: Asterisk 20.11.1
- 101 계정 정상 작동 확인 완료

### 5. 전체 백업 설정 복구

#### 5.1 백업에서 설정 파일 복사
```bash
# 주요 설정 파일들
cp /home/deploy/asterisk-full-backup-20250806-203948/etc-asterisk/extensions.conf config/
cp /home/deploy/asterisk-full-backup-20250806-203948/etc-asterisk/modules.conf config/
cp /home/deploy/asterisk-full-backup-20250806-203948/etc-asterisk/rtp.conf config/
```

#### 5.2 pjsip.conf 통합 및 수정
**복구된 내선번호들**:
- **100번**: pass100! (SIP 소프트폰용)
- **101번**: pass101! (이미 작동 중)
- **102번**: test102 (테스트 계정)
- **6번**: password6 (특수 내선)
- **900번**: ht810fxs900 (HT810 FXS - 아날로그 전화기)
- **901번**: ht810fxs901 (HT810 FXS - 아날로그 전화기)
- **fxo1**: aaabbb111 (HT813 FXO - PSTN 연결용)

**핵심 설정 개선사항**:
- 모든 엔드포인트에 동일한 섹션명 패턴 적용
- NAT 설정 최적화 (force_rport, rewrite_contact, rtp_symmetric)
- 각 내선번호별 특성에 맞는 컨텍스트 설정

### 6. HT813 FXO 등록 문제 해결

#### 6.1 문제 진단
```bash
# HT813이 등록되지 않음을 확인
docker exec asterisk18 asterisk -rx "pjsip show contacts" | grep fxo1
# 결과: Contact 없음
```

#### 6.2 설정 문제 해결
**문제**: fxo1 엔드포인트가 `aors=fxo1-aor`, `auth=fxo1-auth`로 설정되어 있었으나, 실제 섹션은 `[fxo1]`로 생성됨

**해결**: 
```ini
# 변경 전
aors=fxo1-aor
auth=fxo1-auth

# 변경 후  
aors=fxo1
auth=fxo1
```

#### 6.3 결과 확인
```bash
docker exec asterisk18 asterisk -rx "pjsip show endpoints" | grep fxo1
# 결과: fxo1 - Not in use (정상 등록됨)
# Contact: sip:fxo1@192.168.50.200:5062
```

### 7. PSTN IVR 시스템 복구

#### 7.1 음성 파일 경로 수정
```bash
# 음성 파일 위치 확인
docker exec asterisk18 find /var/lib/asterisk/sounds -name "*team-milestone*"
# 결과: /var/lib/asterisk/sounds/team-milestone-new.wav

# extensions.conf 수정
# 변경 전: Background(/var/lib/asterisk/sounds/en/team-milestone-new)
# 변경 후: Background(team-milestone-new)
```

#### 7.2 다이얼플랜 구조
```ini
[from-pstn]  ; PSTN 인바운드 처리
exten => s,1,NoOp(Incoming call from PSTN)
same => n,Answer()
same => n,Wait(2)  ; DTMF 입력 대기
same => n,Background(team-milestone-new)  ; "팀마일스톤입니다" 재생
same => n,WaitExten(3)  ; 추가 입력 대기
same => n,Goto(internal,100,1)  ; 기본적으로 100번 연결

; DTMF 라우팅
exten => 1,1,Goto(internal,100,1)  ; 1번 → 100번
exten => 2,1,Goto(internal,101,1)  ; 2번 → 101번  
exten => 6,1,Goto(internal,6,1)    ; 6번 → 6번
exten => 9,1,Goto(internal,901,1)  ; 9번 → 901번
```

## ✅ 최종 테스트 결과

### 내선번호 인증 테스트
```python
# 모든 6개 내선번호 동시 인증 테스트 성공
extensions_tested = {
    "100": "pass100!",    # ✅ 성공
    "101": "pass101!",    # ✅ 성공  
    "102": "test102",     # ✅ 성공
    "6": "password6",     # ✅ 성공
    "900": "ht810fxs900", # ✅ 성공
    "901": "ht810fxs901"  # ✅ 성공
}
# 결과: 6/6 개 내선번호 인증 성공
```

### PSTN IVR 시스템 테스트
- **024573634** 전화 → **"팀마일스톤입니다"** 음성 재생 → **DTMF 입력에 따른 라우팅** → **100번으로 정상 연결** ✅

### 등록 상태 확인
```bash
docker exec asterisk18 asterisk -rx "pjsip show contacts"
# 결과:
# 100: sip:100@59.6.20.77:60616 (외부 클라이언트)
# 101: sip:101@192.168.50.1:44252 (내부)  
# 102: sip:102@192.168.50.1:45008 (내부)
# 6: sip:6@192.168.50.1:59037 (내부)
# 900: sip:900@192.168.50.1:44200 (내부)
# 901: sip:901@192.168.50.1:58249 (내부)
# fxo1: sip:fxo1@192.168.50.200:5062 (HT813)
```

## 🎉 작업 완료 사항

### ✅ 성공적으로 복구된 구성요소
1. **7개 내선번호 모두 정상 등록 및 인증**
2. **Asterisk 20.11.1 최신 버전 운영**
3. **Docker 컨테이너 환경 안정화**
4. **HT813 FXO 게이트웨이 정상 연결**
5. **PSTN IVR 시스템 완전 복구**
6. **모든 다이얼플랜 및 컨텍스트 복구**

### 📈 시스템 현황
- **운영 환경**: Docker (Alpine Linux + Asterisk 20.11.1)
- **내선 수**: 7개 (100, 101, 102, 6, 900, 901, fxo1)
- **PSTN 연결**: HT813 FXO를 통한 024573634 DID
- **아날로그 전화**: HT810 FXS 900, 901번
- **IVR 기능**: 완전 작동

### 🔧 핵심 기술적 해결사항
1. **PJSIP 설정 패턴 통일**: 동일한 섹션명 사용으로 인증 문제 해결
2. **NAT 최적화**: force_rport, rewrite_contact, rtp_symmetric 설정
3. **Docker 네트워크**: host 모드로 포트 충돌 해결
4. **HT813 등록**: AOR/Auth 섹션명 매칭 문제 해결
5. **음성 파일 경로**: 절대 경로에서 상대 경로로 수정

## 📝 향후 유지보수 참고사항

### 중요 파일 위치
- **설정 파일**: `/home/deploy/asterisk-docker/config/`
- **로그 파일**: `docker logs asterisk18`
- **백업**: `/home/deploy/asterisk-full-backup-20250806-203948/`

### 주요 명령어
```bash
# 컨테이너 재시작
cd /home/deploy/asterisk-docker && docker compose down && docker compose up -d

# 설정 리로드
docker exec asterisk18 asterisk -rx "dialplan reload"

# 상태 확인
docker exec asterisk18 asterisk -rx "pjsip show endpoints"
docker exec asterisk18 asterisk -rx "pjsip show contacts"
```

### 비밀번호 정보
- **100**: pass100!
- **101**: pass101!  
- **102**: test102
- **6**: password6
- **900**: ht810fxs900
- **901**: ht810fxs901
- **fxo1**: aaabbb111

---

**작업 완료**: 2025년 8월 6일 23:07  
**최종 상태**: 모든 시스템 정상 작동 확인 ✅
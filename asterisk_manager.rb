#!/usr/bin/env ruby
# frozen_string_literal: true

require 'fileutils'
require 'yaml'
require 'json'
require 'time'

class AsteriskDockerManager
  attr_reader :config, :backup_dir, :docker_dir

  def initialize(config_file = 'asterisk_config.yml')
    @config_file = config_file
    load_configuration
    @backup_dir = File.expand_path('~/asterisk-backups')
    @docker_dir = File.expand_path('~/asterisk-docker')
    @timestamp = Time.now.strftime('%Y%m%d-%H%M%S')
  end

  # 설정 로드
  def load_configuration
    default_config = {
      'docker' => {
        'image' => 'christosgalano/asterisk:latest',
        'container_name' => 'asterisk-pbx',
        'restart_policy' => 'always',
        'network_mode' => 'host'
      },
      'asterisk' => {
        'version_check' => true,
        'external_domain' => 'home4u.team-milestone.click',
        'sip_port' => 5060,
        'sip_port_alt' => 5062
      },
      'extensions' => {
        '100' => 'pass100!',
        '101' => 'pass101!',
        '102' => 'test102',
        '6' => 'password6',
        '900' => 'ht810fxs900',
        '901' => 'ht810fxs901',
        'fxo1' => 'aaabbb111'
      },
      'backup' => {
        'retention_days' => 30,
        'compression' => true
      }
    }

    if File.exist?(@config_file)
      @config = YAML.load_file(@config_file)
      @config = default_config.merge(@config)
    else
      @config = default_config
      save_configuration
    end
  end

  # 설정 저장
  def save_configuration
    File.write(@config_file, @config.to_yaml)
    puts "📄 설정 파일 저장됨: #{@config_file}"
  end

  # 현재 설정 백업
  def backup_current_config
    puts "🔄 현재 설정 백업 중..."
    
    backup_path = File.join(@backup_dir, "backup-#{@timestamp}")
    FileUtils.mkdir_p(backup_path)

    # Docker 설정 백업
    if File.exist?(@docker_dir)
      puts "📦 Docker 설정 백업 중..."
      FileUtils.cp_r(@docker_dir, File.join(backup_path, 'asterisk-docker'))
    end

    # 컨테이너 상태 정보 저장
    container_info = capture_container_info
    File.write(File.join(backup_path, 'container_info.json'), container_info.to_json)

    # 설정 파일 백업
    config_backup = {
      'timestamp' => @timestamp,
      'config' => @config,
      'backup_path' => backup_path
    }
    File.write(File.join(backup_path, 'backup_info.yml'), config_backup.to_yaml)

    puts "✅ 백업 완료: #{backup_path}"
    backup_path
  end

  # 컨테이너 정보 수집
  def capture_container_info
    info = {}
    
    begin
      # 실행 중인 컨테이너 확인
      containers = `docker ps --filter "name=asterisk" --format "{{.Names}}" 2>/dev/null`.strip
      info['running_containers'] = containers.split("\n").reject(&:empty?)

      # 모든 asterisk 관련 컨테이너
      all_containers = `docker ps -a --filter "name=asterisk" --format "{{.Names}}" 2>/dev/null`.strip
      info['all_containers'] = all_containers.split("\n").reject(&:empty?)

      # 이미지 정보
      images = `docker images --filter "reference=*asterisk*" --format "{{.Repository}}:{{.Tag}}" 2>/dev/null`.strip
      info['images'] = images.split("\n").reject(&:empty?)

    rescue => e
      puts "⚠️  컨테이너 정보 수집 중 오류: #{e.message}"
      info['error'] = e.message
    end

    info
  end

  # 기존 환경 정리
  def cleanup_existing
    puts "🧹 기존 환경 정리 중..."

    # 실행 중인 Asterisk 컨테이너 중지 및 제거
    containers = `docker ps -a --filter "name=asterisk" --format "{{.Names}}" 2>/dev/null`.strip.split("\n")
    containers.each do |container|
      next if container.empty?
      
      puts "  🔴 컨테이너 중지 및 제거: #{container}"
      system("docker stop #{container} 2>/dev/null")
      system("docker rm #{container} 2>/dev/null")
    end

    # 기존 Docker 디렉토리 백업 후 제거
    if File.exist?(@docker_dir)
      backup_path = "#{@docker_dir}.backup.#{@timestamp}"
      FileUtils.mv(@docker_dir, backup_path)
      puts "  📦 기존 디렉토리 백업: #{backup_path}"
    end

    puts "✅ 정리 완료"
  end

  # 최신 Docker 이미지 설치
  def install_latest_asterisk
    puts "🚀 최신 Asterisk Docker 설치 중..."

    # 최신 이미지 Pull
    image = @config['docker']['image']
    puts "  📥 이미지 다운로드: #{image}"
    
    unless system("docker pull #{image}")
      raise "Docker 이미지 다운로드 실패: #{image}"
    end

    # Docker 환경 구성
    setup_docker_environment
    
    puts "✅ Docker 이미지 설치 완료"
  end

  # Docker 환경 설정
  def setup_docker_environment
    puts "🔧 Docker 환경 설정 중..."

    # 디렉토리 구조 생성
    %w[config sounds logs].each do |dir|
      FileUtils.mkdir_p(File.join(@docker_dir, dir))
    end

    # docker-compose.yml 생성
    create_docker_compose

    # Asterisk 설정 파일 생성
    create_asterisk_configs

    puts "✅ Docker 환경 설정 완료"
  end

  # docker-compose.yml 생성
  def create_docker_compose
    compose_content = <<~YAML
      services:
        asterisk:
          image: #{@config['docker']['image']}
          container_name: #{@config['docker']['container_name']}
          restart: #{@config['docker']['restart_policy']}
          network_mode: #{@config['docker']['network_mode']}
          volumes:
            - ./config:/etc/asterisk
            - ./sounds:/var/lib/asterisk/sounds
            - ./logs:/var/log/asterisk
          environment:
            - ASTERISK_UID=1000
            - ASTERISK_GID=1000
          healthcheck:
            test: ["CMD", "asterisk", "-rx", "core show version"]
            interval: 30s
            timeout: 10s
            retries: 3
    YAML

    File.write(File.join(@docker_dir, 'docker-compose.yml'), compose_content)
    puts "  📝 docker-compose.yml 생성"
  end

  # Asterisk 설정 파일 생성
  def create_asterisk_configs
    create_pjsip_conf
    create_extensions_conf
    create_modules_conf
    create_rtp_conf
  end

  # pjsip.conf 생성
  def create_pjsip_conf
    domain = @config['asterisk']['external_domain']
    port1 = @config['asterisk']['sip_port']
    port2 = @config['asterisk']['sip_port_alt']

    content = <<~CONF
      ; PJSIP Configuration for Asterisk - 최신 버전
      ; 생성일: #{Time.now.strftime('%Y-%m-%d %H:%M:%S')}

      [global]
      type=global
      max_forwards=70
      user_agent=Asterisk PBX
      default_realm=asterisk
      keep_alive_interval=300

      ;──────────────────────── UDP 트랜스포트
      [transport-udp]
      type=transport
      protocol=udp
      bind=0.0.0.0:#{port1}
      external_media_address=#{domain}
      external_signaling_address=#{domain}
      local_net=192.168.50.0/24
      local_net=172.16.0.0/12
      local_net=10.0.0.0/8

      [transport-udp-#{port2}]
      type=transport
      protocol=udp
      bind=0.0.0.0:#{port2}
      external_media_address=#{domain}
      external_signaling_address=#{domain}
      local_net=192.168.50.0/24

    CONF

    # HT813 FXO 설정
    content += generate_fxo_config

    # 내선번호 설정 생성
    @config['extensions'].each do |ext, password|
      next if ext == 'fxo1'  # fxo1은 이미 처리됨
      
      content += generate_extension_config(ext, password)
    end

    File.write(File.join(@docker_dir, 'config', 'pjsip.conf'), content)
    puts "  📝 pjsip.conf 생성 (#{@config['extensions'].size}개 내선)"
  end

  # FXO 설정 생성
  def generate_fxo_config
    password = @config['extensions']['fxo1']
    
    <<~CONF
      ;──────────────────────── HT813 FXO (동적 등록용)
      [fxo1]
      type=endpoint
      transport=transport-udp
      context=from-pstn
      disallow=all
      allow=alaw,ulaw
      aors=fxo1
      auth=fxo1
      force_rport=yes
      rewrite_contact=yes
      rtp_symmetric=yes
      direct_media=no
      media_use_received_transport=yes
      identify_by=auth_username
      inband_progress=yes
      dtmf_mode=rfc4733

      [fxo1]
      type=auth
      auth_type=userpass
      username=fxo1
      password=#{password}

      [fxo1]
      type=aor
      max_contacts=1
      remove_existing=yes

      [fxo1-identify]
      type=identify
      endpoint=fxo1
      match=192.168.50.200

    CONF
  end

  # 내선번호 설정 생성
  def generate_extension_config(extension, password)
    context = case extension
              when '100', '101', '102' then 'internal'
              when '6' then 'internal'
              when '900', '901' then 'internal'
              else 'internal'
              end

    <<~CONF
      ;──────────────────────── 내선번호 #{extension}
      [#{extension}]
      type=endpoint
      context=#{context}
      disallow=all
      allow=ulaw,alaw
      auth=#{extension}
      aors=#{extension}
      direct_media=no
      trust_id_inbound=yes
      send_pai=yes
      rtp_symmetric=yes
      force_rport=yes
      rewrite_contact=yes

      [#{extension}]
      type=auth
      auth_type=userpass
      username=#{extension}
      password=#{password}

      [#{extension}]
      type=aor
      max_contacts=5
      remove_existing=yes
      qualify_frequency=60

    CONF
  end

  # extensions.conf 생성
  def create_extensions_conf
    content = <<~CONF
      ; extensions.conf - Asterisk 다이얼플랜
      ; 생성일: #{Time.now.strftime('%Y-%m-%d %H:%M:%S')}

      [general]
      static=yes
      writeprotect=no

      [globals]
      ; 전역 변수 설정

      ;──────────────────────── PSTN 인바운드 (HT813 FXO)
      [from-pstn]
      ; 024573634로 들어온 전화를 IVR로 처리
      exten => s,1,NoOp(Incoming call from PSTN - \${CALLERID(num)})
       same => n,Answer()
       same => n,Wait(2)  ; 2초 동안 대기
       same => n,Verbose(1,Playing announcement with Background)
       same => n,Background(team-milestone-new)  ; 음성 재생 중 DTMF 입력 가능
       same => n,WaitExten(3)  ; 음성 재생 후 3초 동안 추가 입력 대기
       same => n,Goto(internal,100,1)  ; 입력이 없으면 100번으로 연결

      ; 한 자리 내선번호 라우팅
      exten => 1,1,Goto(internal,100,1)
      exten => 2,1,Goto(internal,101,1)
      exten => 6,1,Goto(internal,6,1)
      exten => 9,1,Goto(internal,901,1)

      ; 세 자리 내선번호
      exten => _XXX,1,Goto(internal,\${EXTEN},1)

      ; DID 직접 처리
      exten => 024573634,1,NoOp(Incoming call to 024573634)
       same => n,Goto(s,1)

      ;──────────────────────── 내선번호 다이얼플랜
      [internal]
      ; 내선번호 간 통화
      exten => _1XX,1,NoOp(Calling extension \${EXTEN})
       same => n,Dial(PJSIP/\${EXTEN},30)
       same => n,Voicemail(\${EXTEN}@default,u)
       same => n,Hangup()

      ; 특수 내선들
      exten => 901,1,NoOp(Calling extension 901)
       same => n,Dial(PJSIP/901,30)
       same => n,Hangup()

      exten => 6,1,NoOp(Calling extension 6)
       same => n,Dial(PJSIP/6,30)
       same => n,Voicemail(6@default,u)
       same => n,Hangup()

      exten => 100,1,NoOp(Calling extension 100 from \${CALLERID(num)})
       same => n,Dial(PJSIP/100,30)

      ; 외부 전화 (PSTN으로 발신)
      exten => _0X.,1,NoOp(Outbound call to \${EXTEN})
       same => n,Set(CALLERID(num)=024573634)
       same => n,Dial(PJSIP/\${EXTEN:1}@fxo1)
       same => n,Hangup()

      ; 긴급전화
      exten => 112,1,Dial(PJSIP/112@fxo1)
      exten => 119,1,Dial(PJSIP/119@fxo1)

      ; Echo test
      exten => 999,1,Answer()
       same => n,Echo()
       same => n,Hangup()

      ; Voicemail
      exten => *98,1,VoiceMailMain(\${CALLERID(num)}@default)
       same => n,Hangup()
    CONF

    File.write(File.join(@docker_dir, 'config', 'extensions.conf'), content)
    puts "  📝 extensions.conf 생성"
  end

  # modules.conf 생성
  def create_modules_conf
    content = <<~CONF
      ; modules.conf - Asterisk 모듈 설정
      ; 생성일: #{Time.now.strftime('%Y-%m-%d %H:%M:%S')}

      [modules]
      autoload=yes

      ; PJSIP 사용하므로 chan_sip 비활성화
      noload => chan_sip.so

      ; 기본적으로 필요한 모듈들만 명시적 로드
      load => res_pjsip.so
      load => res_pjsip_session.so
      load => res_pjsip_registrar.so
      load => res_pjsip_authenticator_digest.so
      load => chan_pjsip.so
      load => pbx_config.so
    CONF

    File.write(File.join(@docker_dir, 'config', 'modules.conf'), content)
    puts "  📝 modules.conf 생성"
  end

  # rtp.conf 생성
  def create_rtp_conf
    content = <<~CONF
      ; rtp.conf - RTP 설정
      ; 생성일: #{Time.now.strftime('%Y-%m-%d %H:%M:%S')}

      [general]
      rtpstart=10000
      rtpend=20000
      rtcpinterval=5000
      rtpchecksums=no
      dtmftimeout=3000
    CONF

    File.write(File.join(@docker_dir, 'config', 'rtp.conf'), content)
    puts "  📝 rtp.conf 생성"
  end

  # Docker 컨테이너 시작
  def start_container
    puts "🚀 Asterisk 컨테이너 시작 중..."

    Dir.chdir(@docker_dir) do
      unless system("docker compose up -d")
        raise "Docker 컨테이너 시작 실패"
      end
    end

    # 컨테이너 시작 대기
    puts "  ⏳ 컨테이너 초기화 대기..."
    sleep 10

    # 상태 확인
    check_container_status

    puts "✅ Asterisk 컨테이너 시작 완료"
  end

  # 컨테이너 상태 확인
  def check_container_status
    container_name = @config['docker']['container_name']
    
    # 컨테이너 실행 상태 확인
    status = `docker ps --filter "name=#{container_name}" --format "{{.Status}}" 2>/dev/null`.strip
    
    if status.empty?
      raise "컨테이너가 실행되지 않음: #{container_name}"
    end

    puts "  📊 컨테이너 상태: #{status}"

    # Asterisk 버전 확인
    begin
      version = `docker exec #{container_name} asterisk -rx "core show version" 2>/dev/null`.strip
      puts "  📋 Asterisk 버전: #{version.split("\n").first}" if !version.empty?
    rescue
      puts "  ⚠️  Asterisk 버전 확인 실패 (초기화 중일 수 있음)"
    end
  end

  # 설정 테스트
  def test_configuration
    puts "🧪 설정 테스트 중..."

    container_name = @config['docker']['container_name']

    # PJSIP 엔드포인트 확인
    puts "  📋 PJSIP 엔드포인트 확인..."
    endpoints = `docker exec #{container_name} asterisk -rx "pjsip show endpoints" 2>/dev/null`
    
    if endpoints.include?('No such command')
      puts "  ⚠️  PJSIP 모듈이 아직 로드되지 않음"
      return false
    end

    # 설정된 내선번호 확인
    configured_count = @config['extensions'].size
    found_endpoints = endpoints.scan(/Endpoint:\s+(\w+)/).flatten
    
    puts "  📊 설정된 내선: #{configured_count}개"
    puts "  📊 발견된 엔드포인트: #{found_endpoints.size}개"
    
    if found_endpoints.size >= configured_count - 1  # fxo1은 등록 안 될 수 있음
      puts "  ✅ 엔드포인트 설정 정상"
      return true
    else
      puts "  ❌ 엔드포인트 설정 문제 (#{found_endpoints.join(', ')})"
      return false
    end
  end

  # 백업에서 복구
  def restore_from_backup(backup_path)
    puts "🔄 백업에서 복구 중: #{backup_path}"

    unless File.exist?(backup_path)
      raise "백업 경로가 존재하지 않음: #{backup_path}"
    end

    # 현재 환경 정리
    cleanup_existing

    # 백업 복구
    docker_backup = File.join(backup_path, 'asterisk-docker')
    if File.exist?(docker_backup)
      FileUtils.cp_r(docker_backup, @docker_dir)
      puts "  📦 Docker 설정 복구됨"
    end

    # 백업 정보 로드
    backup_info_file = File.join(backup_path, 'backup_info.yml')
    if File.exist?(backup_info_file)
      backup_info = YAML.load_file(backup_info_file)
      @config = backup_info['config'] if backup_info['config']
      puts "  📄 설정 정보 복구됨"
    end

    # 컨테이너 시작
    start_container

    puts "✅ 백업 복구 완료"
  end

  # 백업 목록 조회
  def list_backups
    return [] unless File.exist?(@backup_dir)

    backups = Dir.glob(File.join(@backup_dir, 'backup-*')).sort.reverse
    
    backups.map do |backup_path|
      info_file = File.join(backup_path, 'backup_info.yml')
      if File.exist?(info_file)
        info = YAML.load_file(info_file)
        {
          path: backup_path,
          timestamp: info['timestamp'],
          created: File.mtime(backup_path)
        }
      else
        {
          path: backup_path,
          timestamp: File.basename(backup_path).gsub('backup-', ''),
          created: File.mtime(backup_path)
        }
      end
    end
  end

  # 전체 설치 프로세스 실행
  def full_installation
    puts "🚀 Asterisk Docker 완전 설치 시작"
    puts "시간: #{Time.now.strftime('%Y-%m-%d %H:%M:%S')}"
    puts "=" * 50

    begin
      # 1. 현재 설정 백업
      backup_path = backup_current_config

      # 2. 기존 환경 정리
      cleanup_existing

      # 3. 최신 Docker 이미지 설치
      install_latest_asterisk

      # 4. 컨테이너 시작
      start_container

      # 5. 설정 테스트
      unless test_configuration
        puts "⚠️  설정 테스트 실패 - 수동 확인 필요"
      end

      puts "=" * 50
      puts "🎉 Asterisk Docker 설치 완료!"
      puts "백업 위치: #{backup_path}"
      puts "Docker 디렉토리: #{@docker_dir}"
      puts "컨테이너: #{@config['docker']['container_name']}"
      
      return true

    rescue => e
      puts "❌ 설치 실패: #{e.message}"
      puts e.backtrace.first(5).join("\n") if $DEBUG
      return false
    end
  end

  # 정리 작업
  def cleanup_old_backups
    return unless File.exist?(@backup_dir)

    retention_days = @config['backup']['retention_days']
    cutoff_time = Time.now - (retention_days * 24 * 60 * 60)

    old_backups = Dir.glob(File.join(@backup_dir, 'backup-*')).select do |backup|
      File.mtime(backup) < cutoff_time
    end

    old_backups.each do |backup|
      FileUtils.rm_rf(backup)
      puts "🗑️  오래된 백업 삭제: #{File.basename(backup)}"
    end

    puts "✅ 백업 정리 완료 (#{retention_days}일 이상 된 백업 삭제)"
  end
end

# 스크립트가 직접 실행되는 경우
if __FILE__ == $0
  manager = AsteriskDockerManager.new

  case ARGV[0]
  when 'install'
    manager.full_installation
  when 'backup'
    backup_path = manager.backup_current_config
    puts "백업 완료: #{backup_path}"
  when 'restore'
    if ARGV[1]
      manager.restore_from_backup(ARGV[1])
    else
      puts "사용법: ruby asterisk_manager.rb restore <백업경로>"
    end
  when 'list'
    backups = manager.list_backups
    if backups.empty?
      puts "백업이 없습니다."
    else
      puts "백업 목록:"
      backups.each do |backup|
        puts "  #{backup[:timestamp]} - #{backup[:path]}"
      end
    end
  when 'cleanup'
    manager.cleanup_old_backups
  when 'test'
    manager.test_configuration
  else
    puts <<~USAGE
      Asterisk Docker Manager 사용법:

      ruby asterisk_manager.rb install   # 전체 설치
      ruby asterisk_manager.rb backup    # 현재 설정 백업
      ruby asterisk_manager.rb restore <백업경로>  # 백업에서 복구
      ruby asterisk_manager.rb list      # 백업 목록
      ruby asterisk_manager.rb cleanup   # 오래된 백업 정리
      ruby asterisk_manager.rb test      # 설정 테스트
    USAGE
  end
end
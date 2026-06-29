Pod::Spec.new do |s|
  s.name             = 'app_log_kit'
  s.version          = '0.0.1'
  s.summary          = 'Local JSON logger and crash diagnostics collector for Flutter.'
  s.description      = <<-DESC
Local JSON logger and crash diagnostics collector for Flutter. It stores logs on
the device and exposes a Flutter in-app log viewer.
                       DESC
  s.homepage         = 'https://example.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'app_log_kit' => 'app_log_kit@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '12.0'
  s.swift_version    = '5.0'
  s.weak_frameworks  = 'MetricKit'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386'
  }
end

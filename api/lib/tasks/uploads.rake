namespace :uploads do
  desc "把本地 public/uploads 的历史图片迁移到对象存储（默认演练，DRY_RUN=false 才真正执行）"
  task migrate_to_s3: :environment do
    abort "UPLOAD_DRIVER 不是 s3，已跳过：请先配置对象存储相关环境变量" unless UploadStorage.s3?

    dry_run = ENV.fetch("DRY_RUN", "true") != "false"
    puts "==> 开始#{dry_run ? '演练（不上传、不写库）' : '迁移'}：#{Rails.root.join('public', 'uploads')}"

    report = LocalUploadsMigrator.new(dry_run: dry_run).call

    puts "扫描文件：#{report.scanned}"
    puts "上传成功：#{report.uploaded}"
    puts "上传失败：#{report.failed}"
    puts "更新记录：#{report.updated}"

    if dry_run
      puts "==> 演练结束；确认无误后执行：DRY_RUN=false bundle exec rake uploads:migrate_to_s3"
    elsif report.failed.positive?
      abort "==> 有 #{report.failed} 个文件上传失败，请检查日志后重跑（已上传对象会被覆盖，可重复执行）"
    else
      puts "==> 迁移完成；确认线上图片可访问后再清理本地 uploads 目录"
    end
  end
end

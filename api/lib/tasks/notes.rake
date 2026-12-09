# 历史笔记正文 HTML 净化：可重复执行，已净化的记录会被跳过
namespace :notes do
  desc "净化历史笔记正文 HTML（可重复执行）"
  task sanitize_sections: :environment do
    changed = 0

    Note.where.not(sections: nil).find_each do |note|
      cleaned = Note.sanitize_sections(note.sections)
      next if cleaned == note.sections

      note.update_column(:sections, cleaned)
      changed += 1
    end

    puts "已净化 #{changed} 条笔记正文"
  end
end

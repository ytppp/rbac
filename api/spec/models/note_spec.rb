require "rails_helper"

RSpec.describe Note, type: :model do
  describe "正文 HTML 净化" do
    it "保存时丢弃脚本标签与事件属性" do
      note = create(:note, sections: [
                      {
                        "type" => "text",
                        "html" => %(<p>正常段落</p><script>alert(1)</script><img src="https://a.test/b.png" onerror="alert(1)">)
                      }
                    ])

      html = note.reload.sections.first["html"]
      expect(html).to include("<p>正常段落</p>")
      expect(html).to include("https://a.test/b.png")
      expect(html).not_to include("script")
      expect(html).not_to include("onerror")
    end

    it "保留排版标签与 class 属性和相对链接" do
      note = create(:note, sections: [
                      { "html" => %(<h2 class="title">标题</h2><a href="/notes/1">链接</a>) }
                    ])

      html = note.reload.sections.first["html"]
      expect(html).to include(%(<h2 class="title">标题</h2>))
      expect(html).to include(%(<a href="/notes/1">链接</a>))
    end

    it "清理 javascript: 伪协议链接" do
      note = create(:note, sections: [
                      { "html" => %(<a href="javascript:alert(1)">点我</a>) }
                    ])

      expect(note.reload.sections.first["html"]).not_to include("javascript:")
    end

    it "没有 sections 时不报错" do
      expect { create(:note, sections: nil) }.not_to raise_error
    end
  end
end

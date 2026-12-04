require "rails_helper"

# Component behaviour; every preview also renders (previews_spec).
RSpec.describe "Components", type: :component do
  describe ButtonComponent do
    it "renders a button, or a link with href, with its icon" do
      render_inline(described_class.new(variant: :primary, type: :submit)) { "Save" }
      expect(page).to have_button("Save", type: "submit")
      render_inline(described_class.new(href: "/x", icon: "plus", data: { turbo_frame: "modal" })) { "New" }
      expect(page).to have_link("New", href: "/x")
      expect(page).to have_css("a[data-turbo-frame=modal] svg")
    end

    it "refuses an unknown variant" do
      expect { described_class.new(variant: :weird) }.to raise_error(KeyError)
    end
  end

  describe BadgeComponent do
    it "maps statuses to tones" do
      render_inline(described_class.for_status("deleted", "Deleted"))
      expect(page).to have_css("span.bg-red-50", text: "Deleted")
      render_inline(described_class.for_status("whatever", "?"))
      expect(page).to have_css("span.bg-slate-100")
    end
  end

  describe IconComponent do
    it "is decorative unless labelled" do
      render_inline(described_class.new("bell"))
      expect(page).to have_css("svg[aria-hidden=true]", visible: :all)
      render_inline(described_class.new("bell", label: "Bell"))
      expect(page).to have_css("svg[role=img][aria-label=Bell]", visible: :all)
    end
  end

  describe CardComponent do
    it "renders the header only when there is one" do
      render_inline(described_class.new) { "Body" }
      expect(page).to have_no_css("header")
      render_inline(described_class.new(title: "T", description: "D")) { |c| c.with_actions { "A" } }
      expect(page).to have_css("header h2", text: "T").and have_text("D").and have_text("A")
    end
  end

  describe PaginationComponent do
    it "keeps the query string and marks the current page" do
      render_inline(described_class.new(page: 2, per: 10, total: 35, params: { q: "x" }))
      expect(page).to have_text("11–20 of 35").or have_text("11–20 dari 35")
      expect(page).to have_css("[aria-current=page]", text: "2")
      expect(page).to have_link(href: "?page=3&q=x")
    end

    it "renders nothing without rows" do
      expect(render_inline(described_class.new(page: 1, per: 10, total: 0, params: {})).to_html).to be_blank
    end
  end

  describe SortLinkComponent do
    it "toggles the direction of the active column and resets the page" do
      render_inline(described_class.new(column: "email", label: "Email", params: { sort: "email", order: "desc", page: 4 }))
      expect(page).to have_link("Email", href: "?order=asc&page=1&sort=email")
      render_inline(described_class.new(column: "name", label: "Name", params: { sort: "email" }))
      expect(page).to have_link("Name", href: "?order=desc&page=1&sort=name")
    end
  end

  describe FlashComponent do
    it "uses role=alert for alerts and skips empty flashes" do
      render_inline(described_class.new(flash: { alert: "Nope", notice: "" }))
      expect(page).to have_css("[role=alert]", text: "Nope")
      expect(page).to have_no_css("[role=status]")
      expect(render_inline(described_class.new(flash: {})).to_html).to be_blank
    end
  end

  describe AvatarComponent do
    it "falls back to initials" do
      render_inline(described_class.new(user: User.new(full_name: "Siti Rahma", email: "s@x.id")))
      expect(page).to have_text("SR")
    end
  end

  describe NavItemComponent do
    it "marks the current page" do
      render_inline(described_class.new(label: "Users", href: "/admin/users", icon: "users", active: true))
      expect(page).to have_css("a[aria-current=page]", text: "Users")
    end
  end

  describe ModalComponent do
    it "is a labelled dialog inside the modal frame" do
      render_inline(described_class.new(title: "Edit")) { "Body" }
      expect(page).to have_css("turbo-frame#modal dialog[aria-labelledby=modal-title]", visible: :all)
      expect(page).to have_css("#modal-title", text: "Edit", visible: :all)
    end
  end

  describe StatComponent do
    it "links when given an href" do
      render_inline(described_class.new(label: "Users", value: 5, icon: "users", href: "/admin/users"))
      expect(page).to have_link(href: "/admin/users")
      expect(page).to have_text("5")
    end
  end

  describe "EmptyStateComponent and PageHeaderComponent" do
    it "render their text" do
      render_inline(EmptyStateComponent.new(title: "Nothing", description: "Yet"))
      expect(page).to have_text("Nothing").and have_text("Yet")
      render_inline(PageHeaderComponent.new(title: "Users", subtitle: "All of them")) { |h| h.with_actions { "Act" } }
      expect(page).to have_css("h1", text: "Users").and have_text("Act")
    end
  end
end

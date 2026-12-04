# The default form builder: every field gets a <label>, the input styling,
# its hint and its first error, wired with aria-invalid / aria-describedby
# so screen readers announce them.
#
#   <%= form_with model: @user do |f| %>
#     <%= f.field :email, as: :email_field, hint: t(".email_hint") %>
#     <%= f.check :is_active %>
#     <%= f.submit %>
class AppFormBuilder < ActionView::Helpers::FormBuilder
  def field(attribute, as: :text_field, label: nil, hint: nil, choices: nil, wrapper_class: nil, **options)
    error = error_for(attribute)
    hint_id = "#{field_id(attribute)}_hint" if hint
    error_id = "#{field_id(attribute)}_error" if error
    options[:class] = [ "input", options[:class] ].compact.join(" ")
    options[:"aria-invalid"] = true if error
    options[:"aria-describedby"] = [ hint_id, error_id ].compact.join(" ").presence
    input = as == :select ? select(attribute, choices, { include_blank: options.delete(:include_blank) }, options) : public_send(as, attribute, options)

    @template.tag.div(class: wrapper_class) do
      @template.safe_join([
        label(attribute, label || label_text(attribute), class: "label"),
        input,
        (@template.tag.p(hint, id: hint_id, class: "hint") if hint),
        (@template.tag.p(error, id: error_id, class: "field-error") if error)
      ].compact)
    end
  end

  def check(attribute, label: nil, hint: nil, **options)
    @template.tag.div(class: "flex items-start gap-3") do
      @template.safe_join([
        check_box(attribute, { class: "mt-0.5 size-4 rounded border-slate-300 text-brand-600 focus:ring-brand-600" }.merge(options)),
        @template.tag.div do
          @template.safe_join([ label(attribute, label || label_text(attribute), class: "text-sm font-medium text-slate-800"),
                               (@template.tag.p(hint, class: "hint") if hint) ].compact)
        end
      ])
    end
  end

  # Errors not tied to a visible field (base errors and the like).
  def error_summary(*attributes)
    messages = object.errors.select { it.attribute == :base || attributes.include?(it.attribute) }.map(&:full_message)
    return if messages.empty?
    @template.tag.div(class: "rounded-md border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-900", role: "alert") do
      @template.safe_join(messages.map { @template.tag.p(it) })
    end
  end

  def submit(value = nil, variant: :primary, **options)
    @template.render(ButtonComponent.new(variant:, type: :submit, **options)) { value || submit_default_value }
  end

  private

  def error_for(attribute) = object.respond_to?(:errors) ? object.errors.full_messages_for(attribute).first : nil
  def label_text(attribute) = object.class.respond_to?(:human_attribute_name) ? object.class.human_attribute_name(attribute) : attribute.to_s.humanize
end

class AvatarComponentPreview < ViewComponent::Preview
  # @param size select { choices: [sm, md, lg] }
  def initials(size: "md", name: "Siti Rahma") = render(AvatarComponent.new(user: User.new(full_name: name, email: "siti@example.com"), size: size.to_sym))
end

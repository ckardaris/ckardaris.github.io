# Merges a layout's `extra_tags` into each post's real tags,
# so page.tags, site.tags and jekyll_tagging pages treat them exactly like front-matter tags.
Jekyll::Hooks.register :site, :post_read do |site|
  site.posts.docs.each do |post|
    layout = site.layouts[post.data["layout"]]
    extra_tags = []
    title_prefix = nil
    # Walk the layout chain so child and parent layouts both contribute.
    while layout
      # Array() keeps list entries intact ("in the fox's den"); .to_s.split would break them on spaces.
      extra_tags |= layout.data["extra_tags"].to_s.split
      # ||= : nearest layout wins. Plain `=` let the root layout (no prefix) reset it to nil.
      title_prefix ||= layout.data["title_prefix"]
      layout = site.layouts[layout.data["layout"]]
    end
    post.data["tags"] = Array(post.data["tags"]) | extra_tags unless extra_tags.empty?
    post.data["title"] = "#{title_prefix}#{post.data['title']}" if title_prefix
  end
end

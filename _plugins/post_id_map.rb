# Calls Jekyll's own `smartify` Liquid filter, so it tracks Jekyll changes.
# Docs: https://jekyllrb.com/docs/liquid/filters/
smartify = Liquid::Template.parse("{{ title | smartify }}")

Jekyll::Hooks.register :site, :post_read do |site|
  map = {}

  site.posts.each do |post|
    map[post.id] = {}
    # smartify reads the site from the Liquid context: it calls
    # @context.registers[:site].find_converter_instance(...) to get the SmartyPants converter.
    # Without registers: { site: site }, that lookup hits nil and raises NoMethodError.
    map[post.id]["title"] = smartify.render({ "title" => post.data["title"] }, registers: { site: site }).strip
    map[post.id]["date"] = post.data["date"]
  end

  # Create yml file for use in scripts.
  data_path = File.join(site.source, "_scripts/data", "post_id_map.yml")
  FileUtils.mkdir_p(File.dirname(data_path))
  File.write(data_path, YAML.dump(map))

  # Also inject into site.data immediately.
  site.data["post_id_map"] = map
end

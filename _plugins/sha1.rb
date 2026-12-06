require 'digest'

module Jekyll
  module Sha1Filter
    def sha1(input)
      Digest::SHA1.hexdigest(input.to_s)
    end
  end
end

Liquid::Template.register_filter(Jekyll::Sha1Filter)

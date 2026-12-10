module Translated
  extend ActiveSupport::Concern

  class_methods do
    def translates(*fields)
      fields.each do |field|
        define_method(field) do
          public_send("#{field}_#{I18n.locale}").presence || public_send("#{field}_#{I18n.default_locale}")
        end
      end
    end
  end
end

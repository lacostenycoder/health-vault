# frozen_string_literal: true

module Searchable
  extend ActiveSupport::Concern

  included do
    scope :search, ->(query) { where('1=0') } # Default empty scope, to be overridden
  end

  class_methods do
    def fuzzy_search(query, fields)
      return none if query.blank? || fields.empty?
      
      conditions = fields.map do |field|
        "LOWER(#{field}) LIKE ?"
      end
      
      search_term = "%#{query.downcase}%"
      where(
        conditions.join(' OR '),
        *([search_term] * fields.length)
      )
    end

    def exact_search(query, fields)
      return none if query.blank? || fields.empty?
      
      conditions = fields.map do |field|
        "LOWER(#{field}) = ?"
      end
      
      search_term = query.downcase
      where(
        conditions.join(' OR '),
        *([search_term] * fields.length)
      )
    end

    def date_range_search(start_date, end_date, field = :created_at)
      return all if start_date.blank? && end_date.blank?
      
      scope = all
      scope = scope.where("#{field} >= ?", start_date) if start_date.present?
      scope = scope.where("#{field} <= ?", end_date) if end_date.present?
      scope
    end
  end

  def highlighted_field(field_name, query)
    return self[field_name] if query.blank?
    
    field_value = self[field_name]&.to_s
    return field_value if field_value.blank?
    
    # Simple highlighting - in production you'd use a more sophisticated approach
    field_value.gsub(/(#{Regexp.escape(query)})/i, '<mark>\1</mark>')
  end
end
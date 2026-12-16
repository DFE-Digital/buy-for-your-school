module MarkdownHelper
  ALLOWED_TAGS = %w[p h1 h2 h3 h4 h5 h6 a ul ol li strong em br img table thead tbody tr th td caption blockquote div hr details summary dl dt dd].freeze
  ALLOWED_ATTRIBUTES = %w[href src alt target rel class id style start].freeze
  # Link text wrapped in "==" renders as a GOV.UK button:
  #   "[==Start now==>](/url)" - start button with an arrow icon
  #   "[==Contact us==](/url)" - standard button without an arrow icon
  #   "[==Sign in==](/auth/dfe)" - standard button that submits a POST request to DfE Sign-in
  #   "[==Start now==>](/procurement-support/start)" - start button with an arrow icon that submits a POST request
  CTA_BUTTON_PATTERN = /\A==(.+?)==\s*(>)?\z/m
  DFE_SIGN_IN_PATH = "/auth/dfe".freeze
  PROCUREMENT_SUPPORT_START_PATH = "/procurement-support/start".freeze
  # Buttons linking to these paths are rendered as forms that submit a POST request
  POST_BUTTON_PATHS = [DFE_SIGN_IN_PATH, PROCUREMENT_SUPPORT_START_PATH].freeze

  def render_markdown_to_html(markdown_content)
    return "" if markdown_content.blank?

    html = Kramdown::Document.new(markdown_content).to_html
    html = sanitize(html, tags: ALLOWED_TAGS, attributes: ALLOWED_ATTRIBUTES)

    return html.html_safe unless html.match?(/href|<p\b|<h1\b|<h2\b|<h3\b|<hr\b|<ol\b|<ul\b|<img\b|<table\b|<details\b|<dl\b/)

    doc = Nokogiri::HTML.fragment(html)

    doc = update_class(doc, "h1", "govuk-heading-l")
    doc = update_class(doc, "h2", "govuk-heading-m")
    doc = update_class(doc, "h3", "govuk-heading-s")
    doc = update_class(doc, "p", "govuk-body")
    doc = update_class(doc, "ul", "govuk-list govuk-list--bullet")
    doc = update_class(doc, "ol", "govuk-list govuk-list--number")
    doc = update_class(doc, "hr", "govuk-section-break govuk-section-break--m govuk-section-break--visible")
    doc = update_class(doc, "img", "govuk-!-width-full")

    doc = process_ul_component(doc) if doc.css("ul").any?
    doc = process_link_component(doc) if doc.css("a").any?
    doc = process_table_component(doc) if doc.css("table").any?
    doc = process_accordion_component(doc) if doc.css("details").any?
    doc = process_blockquote_component(doc) if doc.css("blockquote").any?
    doc = process_details_component(doc) if doc.css("dl").any?

    doc.to_html.html_safe
  end

  def update_class(doc, tag_type, class_name)
    return doc unless doc.at_css(tag_type)

    doc.css(tag_type).each do |tag|
      unless tag["class"] && tag["class"].include?(class_name)
        tag["class"] = [tag["class"], class_name].compact.join(" ")
      end
    end

    doc
  end

private

  # Lists whose items all start with "— " render with dashes instead of bullets
  def process_ul_component(doc)
    doc.css("ul").each do |ul|
      items = ul.css("> li")
      next unless items.any? && items.all? { |li| li.text.lstrip.start_with?("— ") }

      ul["class"] = "govuk-list dash-list"
      items.each do |li|
        text_node = li.xpath(".//text()").find { |node| node.text.strip.present? }
        text_node.content = text_node.text.sub(/\A\s*— /, "")
      end
    end

    doc
  end

  def process_link_component(doc)
    doc.css("a[href]").each do |link|
      external_link_attributes(link["href"]).each do |key, value|
        link[key] = value
      end

      match = link.text.strip.match(CTA_BUTTON_PATTERN)
      next unless match

      text = match[1].strip
      html_attributes = link.attributes.slice("target", "rel").transform_values(&:value)

      start_button = match[2] == ">"
      post_button = POST_BUTTON_PATHS.include?(link["href"])

      button = if start_button
                 govuk_start_button(text:, href: link["href"], as_button: post_button, html_attributes:)
               elsif post_button
                 govuk_button_to(text, link["href"])
               else
                 govuk_button_link_to(text, link["href"], **html_attributes.symbolize_keys)
               end

      # A <form> can't be nested in a <p>, so replace the wrapping paragraph when the button is its only content
      parent = link.parent
      if post_button && parent&.name == "p" && parent.text.strip == link.text.strip
        parent.replace(button.to_s)
      else
        link.replace(button.to_s)
      end
    end

    update_class(doc, "a[href]:not(.govuk-button)", "govuk-link")
  end

  def process_table_component(doc)
    doc = update_class(doc, "table", "govuk-table")
    doc = update_class(doc, "thead", "govuk-table__head")
    doc = update_class(doc, "tbody", "govuk-table__body")
    doc = update_class(doc, "tr", "govuk-table__row")
    doc = update_class(doc, "th", "govuk-table__header")
    doc = update_class(doc, "td", "govuk-table__cell")

    doc.css('th[style="text-align:right;"]').each do |th|
      th["class"] = [th["class"], "govuk-table__header--numeric"].compact.join(" ")
      th.remove_attribute("style")
    end

    doc.css('td[style="text-align:right;"]').each do |td|
      td["class"] = [td["class"], "govuk-table__cell--numeric"].compact.join(" ")
      td.remove_attribute("style")
    end

    doc.css("th").each do |th|
      th["scope"] ||= "col"
    end

    doc
  end

  # <details> blocks render as the GOV.UK accordion component: each <summary> becomes a section heading,
  # with the content that follows it (up to the next <summary>) as the section body. A single <details>
  # can hold several <summary> sections, and consecutive <details> blocks are grouped into one accordion.
  def process_accordion_component(doc)
    document = doc.document

    doc.css("details").each do |details|
      summary = details.at_css("> summary")
      next unless summary

      accordion = details.previous_element
      unless accordion && accordion["data-module"] == "govuk-accordion"
        accordion = document.create_element("div", class: "govuk-accordion", "data-module": "govuk-accordion", id: "accordion-#{SecureRandom.hex(4)}")
        details.add_previous_sibling(accordion)
      end

      content = nil
      details.children.each do |child|
        if child.element? && child.name == "summary"
          content = add_accordion_section(accordion, child)
        elsif content
          paragraph = content.at_css("> p.govuk-body")

          if paragraph && paragraph.children.empty? && child.text?
            next if child.text.strip.empty?

            paragraph.add_child(child)
          elsif paragraph && paragraph.children.empty? && child.element? && child.name == "p"
            child.children.each { |node| paragraph.add_child(node) }
            child.remove
          else
            content.add_child(child)
          end
        end
      end

      details.remove
    end

    doc
  end

  def add_accordion_section(accordion, summary)
    document = accordion.document
    index = accordion.css("> .govuk-accordion__section").size + 1

    section = accordion.add_child(document.create_element("div", class: "govuk-accordion__section"))
    header = section.add_child(document.create_element("div", class: "govuk-accordion__section-header"))
    heading = header.add_child(document.create_element("h2", class: "govuk-accordion__section-heading"))
    button = heading.add_child(document.create_element("span", class: "govuk-accordion__section-button", id: "#{accordion['id']}-heading-#{index}"))
    summary.children.each { |child| button.add_child(child) }

    content = section.add_child(document.create_element("div", class: "govuk-accordion__section-content", id: "#{accordion['id']}-content-#{index}"))
    content.add_child(document.create_element("p", class: "govuk-body"))
    content
  end

  def process_details_component(doc)
    document = doc.document
    doc.css("dl").each do |definition_list|
      details = nil

      definition_list.css("dt, dd").select { |item| item.parent == definition_list }.each do |item|
        if item.name == "dt"
          details = document.create_element("details", class: "govuk-details")
          summary = details.add_child(document.create_element("summary", class: "govuk-details__summary"))
          summary_text = summary.add_child(document.create_element("span", class: "govuk-details__summary-text"))
          item.children.each { |node| summary_text.add_child(node) }
          definition_list.add_previous_sibling(details)
        elsif details
          details_text = details.at_css("> .govuk-details__text") || details.add_child(document.create_element("div", class: "govuk-details__text"))
          item.children.each { |node| details_text.add_child(node) }
        end
      end

      definition_list.remove
    end

    doc
  end

  def process_blockquote_component(doc)
    doc.css("blockquote").each do |blockquote|
      inset_text = Nokogiri::XML::Node.new("div", doc)
      inset_text["class"] = "govuk-inset-text"

      inset_text.content = blockquote.text.strip

      blockquote.replace(inset_text)
    end

    doc
  end
end

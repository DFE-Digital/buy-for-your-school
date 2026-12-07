require "rails_helper"

RSpec.describe MarkdownHelper, type: :helper do
  describe "#render_markdown_to_html" do
    it "adds external link attributes to links" do
      markdown = "[Internal](/internal) [External](https://example.com)"
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<a href="/internal" class="govuk-link">Internal</a>')
      expect(html).to include('<a href="https://example.com" target="_blank" rel="noopener noreferrer" class="govuk-link">External</a>')
    end

    it "renders links wrapped in == with a trailing > as GOV.UK start buttons" do
      markdown = "[==Start now==>](/start) [Normal](/normal)"
      html = helper.render_markdown_to_html(markdown)
      button = Nokogiri::HTML.fragment(html).at_css("a.govuk-button--start")
      expect(button["href"]).to eq("/start")
      expect(button["class"]).to eq("govuk-button govuk-button--start")
      expect(button["role"]).to eq("button")
      expect(button["data-module"]).to eq("govuk-button")
      expect(button.text).to eq("Start now")
      expect(button.at_css("svg.govuk-button__start-icon path")).to be_present
      expect(html).to include('<a href="/normal" class="govuk-link">Normal</a>')
      expect(html).not_to include("==")
    end

    it "renders start buttons with relative links without opening a new tab" do
      markdown = "[==Start now==>](/energy/before-you-start)"
      html = helper.render_markdown_to_html(markdown)
      button = Nokogiri::HTML.fragment(html).at_css("a.govuk-button--start")
      expect(button["href"]).to eq("/energy/before-you-start")
      expect(button["target"]).to be_nil
      expect(button["rel"]).to be_nil
      expect(button.text).to eq("Start now")
      expect(button.at_css("svg.govuk-button__start-icon")).to be_present
    end

    it "renders links wrapped in == without a trailing > as GOV.UK buttons without an arrow icon" do
      markdown = "[==Contact us==](/contact) [Normal](/normal)"
      html = helper.render_markdown_to_html(markdown)
      button = Nokogiri::HTML.fragment(html).at_css("a.govuk-button")
      expect(button["href"]).to eq("/contact")
      expect(button["class"]).to eq("govuk-button")
      expect(button.text).to eq("Contact us")
      expect(button.at_css("svg")).to be_nil
      expect(html).to include('<a href="/normal" class="govuk-link">Normal</a>')
      expect(html).not_to include("==")
    end

    it "renders links wrapped in == to /auth/dfe as GOV.UK buttons that submit a POST request" do
      markdown = "[==Continue==](/auth/dfe)"
      html = helper.render_markdown_to_html(markdown)
      fragment = Nokogiri::HTML.fragment(html)
      form = fragment.at_css("form")
      expect(form["action"]).to eq("/auth/dfe")
      expect(form["method"]).to eq("post")
      expect(form.at_css("button.govuk-button").text.strip).to eq("Continue")
      expect(fragment.at_css("p form")).to be_nil
      expect(fragment.at_css("a")).to be_nil
      expect(html).not_to include("==")
    end

    it "renders start buttons to /procurement-support/start as GOV.UK start buttons that submit a POST request" do
      markdown = "Some intro\n\n[==Start now==>](/procurement-support/start)"
      html = helper.render_markdown_to_html(markdown)
      fragment = Nokogiri::HTML.fragment(html)
      form = fragment.at_css("form")
      expect(form["action"]).to eq("/procurement-support/start")
      expect(form["method"]).to eq("post")
      expect(form.at_css("button.govuk-button.govuk-button--start").text.strip).to eq("Start now")
    end

    it "add the correct css class for h2 and paragraph tags" do
      markdown = "## This a heading\nThis is a random paragraph"
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<h2 id="this-a-heading" class="govuk-heading-m">This a heading</h2>')
      expect(html).to include('<p class="govuk-body">This is a random paragraph</p>')
    end

    it "adds the correct css class for h1 heading" do
      markdown = "# H1 heading"
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<h1 id="h1-heading" class="govuk-heading-l">H1 heading</h1>')
    end

    it "adds the correct css class for h3 heading" do
      markdown = "### H3 heading"
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<h3 id="h3-heading" class="govuk-heading-s">H3 heading</h3>')
    end

    it "adds the correct css class for a section break" do
      markdown = "---"
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<hr class="govuk-section-break govuk-section-break--m govuk-section-break--visible">')
    end

    it "adds the correct css class for an unordered list" do
      markdown = <<~MD
        - bullet 1
        - bullet 2
        - bullet 3
      MD
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<ul class="govuk-list govuk-list--bullet">')
    end

    it "adds the correct css class for an ordered list" do
      markdown = <<~MD
        1. first point
        2. second point
        3. third point
      MD
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<ol class="govuk-list govuk-list--number">')
    end

    it "adds the correct css class for an ordered list with a break inbetween numbers" do
      markdown = <<~MD
        1. First item
        2. Second item

        ## Heading

        <ol start="3">
        <li>Third item</li>
        <li>Fourth item</li>
        </ol>
      MD
      html = helper.render_markdown_to_html(markdown)
      expect(html).to include('<ol start="3" class="govuk-list govuk-list--number">')
    end

    it "renders markdown tables with GOV.UK table classes" do
      markdown = <<~MD
        | Scenario | Status |
        | ------- | ---- |
        | DfE approved energy | Compliant |
        | Non-DfE approved energy | Non-compliant |
      MD

      html = helper.render_markdown_to_html(markdown)

      expect(html).to include('class="govuk-table"')
      expect(html).to include('class="govuk-table__head"')
      expect(html).to include('class="govuk-table__body"')
      expect(html).to include('class="govuk-table__row"')
      expect(html).to include('class="govuk-table__header"')
      expect(html).to include('class="govuk-table__cell"')

      expect(html).to include("Scenario")
      expect(html).to include("Status")
      expect(html).to include("DfE approved energy")
      expect(html).to include("Compliant")
    end

    it "adds GOV.UK numeric classes to right-aligned columns" do
      markdown = <<~MD
        | Scenario | Quote |
        | ------- | ---: |
        | DfE approved energy | £100 |
        | Non-DfE approved energy | £1000 |
      MD

      html = helper.render_markdown_to_html(markdown)

      expect(html).to include("govuk-table__header--numeric")
      expect(html).to include("govuk-table__cell--numeric")
    end

    it "renders blockquotes as GOV.UK inset text" do
      markdown = "> Important buying information"

      html = helper.render_markdown_to_html(markdown)

      expect(html).to include('class="govuk-inset-text"')
      expect(html).not_to include("<blockquote>")
      expect(html).not_to include("<p>")
      expect(html).to include("Important buying information")
    end

    it "renders <details> blocks as GOV.UK accordion sections" do
      markdown = <<~MD
        <details>
          <summary>More info</summary>
          <p>Hidden text</p>
          <ul><li>Point</li></ul>
        </details>
      MD
      doc = Nokogiri::HTML.fragment(helper.render_markdown_to_html(markdown))
      expect(doc.at_css("details")).to be_nil

      accordion = doc.at_css("div.govuk-accordion[data-module='govuk-accordion']")
      expect(accordion["id"]).to match(/\Aaccordion-\h{8}\z/)

      section = accordion.at_css("> div.govuk-accordion__section")
      button = section.at_css("> div.govuk-accordion__section-header > h2.govuk-accordion__section-heading > span.govuk-accordion__section-button")
      expect(button.text).to eq("More info")
      expect(button["id"]).to eq("#{accordion['id']}-heading-1")

      content = section.at_css("> div.govuk-accordion__section-content")
      expect(content["id"]).to eq("#{accordion['id']}-content-1")
      expect(content.at_css("p.govuk-body").text).to eq("Hidden text")
      expect(content.at_css("ul.govuk-list li").text).to eq("Point")
    end

    it "renders each <summary> in a single <details> block as its own accordion section" do
      markdown = <<~MD
        <details>
        <summary>Click to expand 1</summary>

        Section 1 content

        <summary>Click to expand 2</summary>

        Section 2 content

        </details>
      MD
      doc = Nokogiri::HTML.fragment(helper.render_markdown_to_html(markdown))
      accordions = doc.css("div.govuk-accordion")
      expect(accordions.size).to eq(1)

      accordion = accordions.first
      sections = accordion.css("> div.govuk-accordion__section")
      expect(sections.map { |s| s.at_css(".govuk-accordion__section-button").text }).to eq(["Click to expand 1", "Click to expand 2"])
      expect(sections.map { |s| s.at_css(".govuk-accordion__section-content").text.strip }).to eq(["Section 1 content", "Section 2 content"])
      expect(sections.map { |s| s.at_css(".govuk-accordion__section-content")["id"] }).to eq(%W[#{accordion['id']}-content-1 #{accordion['id']}-content-2])
      expect(doc.at_css("summary")).to be_nil
    end

    it "groups consecutive <details> blocks into one accordion" do
      markdown = <<~MD
        <details><summary>First</summary><p>One</p></details>
        <details><summary>Second</summary><p>Two</p></details>

        Between

        <details><summary>Third</summary><p>Three</p></details>
      MD
      doc = Nokogiri::HTML.fragment(helper.render_markdown_to_html(markdown))
      accordions = doc.css("div.govuk-accordion")
      expect(accordions.size).to eq(2)
      expect(accordions.first.css(".govuk-accordion__section-button").map(&:text)).to eq(%w[First Second])
      expect(accordions.last.css(".govuk-accordion__section-button").map(&:text)).to eq(%w[Third])
      expect(accordions.map { |a| a["id"] }.uniq.size).to eq(2)
    end

    it "renders definition lists as GOV.UK details components" do
      markdown = <<~MD
        First Term
        : This is the definition of the first term.

        Second Term
        : This is one definition of the second term.
        : This is another definition of the second term.
      MD
      doc = Nokogiri::HTML.fragment(helper.render_markdown_to_html(markdown))
      expect(doc.at_css("dl, dt, dd")).to be_nil

      details = doc.css("details.govuk-details")
      expect(details.size).to eq(2)
      expect(details.map { |d| d.at_css("> summary.govuk-details__summary > span.govuk-details__summary-text").text }).to eq(["First Term", "Second Term"])

      texts = details.map { |d| d.at_css("> div.govuk-details__text").text }
      expect(texts.first).to eq("This is the definition of the first term.")
      expect(texts.last).to include("This is one definition of the second term.")
      expect(texts.last).to include("This is another definition of the second term.")
    end

    describe "sanitization" do
      it "strips script tags" do
        markdown = "<script>alert('xss')</script>"
        html = helper.render_markdown_to_html(markdown)
        expect(html).not_to include("<script")
        expect(html).not_to include("</script>")
      end

      it "strips iframe tags" do
        markdown = "<iframe src='https://evil.com'></iframe>"
        html = helper.render_markdown_to_html(markdown)
        expect(html).not_to include("<iframe")
      end

      it "strips style tags" do
        markdown = "<style>body { display: none; }</style>"
        html = helper.render_markdown_to_html(markdown)
        expect(html).not_to include("<style>")
      end

      it "strips event handler attributes" do
        markdown = "<a href='/safe' onclick='alert(1)'>Click</a>"
        html = helper.render_markdown_to_html(markdown)
        expect(html).not_to include("onclick")
        expect(html).to include('href="/safe"')
      end

      it "strips onerror attributes from images" do
        markdown = "<img src='x' onerror='alert(1)'>"
        html = helper.render_markdown_to_html(markdown)
        expect(html).not_to include("onerror")
      end

      it "allows safe tags and attributes" do
        markdown = "<a href='https://gov.uk' title='Gov'>Link</a>"
        html = helper.render_markdown_to_html(markdown)
        expect(html).to include('href="https://gov.uk"')
        expect(html).not_to include("title")
      end
    end
  end
end

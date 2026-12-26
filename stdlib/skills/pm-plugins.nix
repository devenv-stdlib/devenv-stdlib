# Optional product management plugins shipped by stdlib.devenv.load.
# Enable a plugin with stdlib.skills.plugins.<plugin>.enable, or one skill
# with skills.<name>.enable. Licenses: MIT (phuryn/pm-skills and
# phuryn/product-engineering).
{
  pm-product-discovery = {
    description = "Product discovery skills for PMs: ideation, experiments, assumption testing, feature prioritization, and customer interview synthesis.";
    skills = [
      {
        name = "analyze-feature-requests";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/analyze-feature-requests";
      }
      {
        name = "brainstorm-experiments-existing";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/brainstorm-experiments-existing";
      }
      {
        name = "brainstorm-experiments-new";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/brainstorm-experiments-new";
      }
      {
        name = "brainstorm-ideas-existing";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/brainstorm-ideas-existing";
      }
      {
        name = "brainstorm-ideas-new";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/brainstorm-ideas-new";
      }
      {
        name = "identify-assumptions-existing";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/identify-assumptions-existing";
      }
      {
        name = "identify-assumptions-new";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/identify-assumptions-new";
      }
      {
        name = "interview-script";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/interview-script";
      }
      {
        name = "metrics-dashboard";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/metrics-dashboard";
      }
      {
        name = "opportunity-solution-tree";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/opportunity-solution-tree";
      }
      {
        name = "prioritize-assumptions";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/prioritize-assumptions";
      }
      {
        name = "prioritize-features";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/prioritize-features";
      }
      {
        name = "summarize-interview";
        source = "phuryn/pm-skills";
        path = "pm-product-discovery/skills/summarize-interview";
      }
    ];
  };
  pm-product-strategy = {
    description = "Product strategy skills for PMs: vision, strategy canvas, value propositions, lean canvas, business model canvas, SWOT, PESTLE, Ansoff Matrix, Porter's Five Forces, and monetization.";
    skills = [
      {
        name = "ansoff-matrix";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/ansoff-matrix";
      }
      {
        name = "business-model";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/business-model";
      }
      {
        name = "lean-canvas";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/lean-canvas";
      }
      {
        name = "monetization-strategy";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/monetization-strategy";
      }
      {
        name = "pestle-analysis";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/pestle-analysis";
      }
      {
        name = "porters-five-forces";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/porters-five-forces";
      }
      {
        name = "pricing-strategy";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/pricing-strategy";
      }
      {
        name = "product-strategy";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/product-strategy";
      }
      {
        name = "product-vision";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/product-vision";
      }
      {
        name = "startup-canvas";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/startup-canvas";
      }
      {
        name = "swot-analysis";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/swot-analysis";
      }
      {
        name = "value-proposition";
        source = "phuryn/pm-skills";
        path = "pm-product-strategy/skills/value-proposition";
      }
    ];
  };
  pm-execution = {
    description = "Execution and product management skills: PRDs, OKRs, roadmaps, sprints, pre-mortems, stakeholder maps, user stories, prioritization frameworks, live Q&A and polls, and more.";
    skills = [
      {
        name = "brainstorm-okrs";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/brainstorm-okrs";
      }
      {
        name = "create-prd";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/create-prd";
      }
      {
        name = "dummy-dataset";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/dummy-dataset";
      }
      {
        name = "job-stories";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/job-stories";
      }
      {
        name = "live-polls";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/live-polls";
      }
      {
        name = "live-qa";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/live-qa";
      }
      {
        name = "outcome-roadmap";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/outcome-roadmap";
      }
      {
        name = "pre-mortem";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/pre-mortem";
      }
      {
        name = "prioritization-frameworks";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/prioritization-frameworks";
      }
      {
        name = "release-notes";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/release-notes";
      }
      {
        name = "retro";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/retro";
      }
      {
        name = "sprint-plan";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/sprint-plan";
      }
      {
        name = "stakeholder-map";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/stakeholder-map";
      }
      {
        name = "strategy-red-team";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/strategy-red-team";
      }
      {
        name = "summarize-meeting";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/summarize-meeting";
      }
      {
        name = "test-scenarios";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/test-scenarios";
      }
      {
        name = "user-stories";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/user-stories";
      }
      {
        name = "wwas";
        source = "phuryn/pm-skills";
        path = "pm-execution/skills/wwas";
      }
    ];
  };
  pm-market-research = {
    description = "Market research skills for PMs: user personas, market segmentation, sentiment analysis, competitive analysis, and survey design.";
    skills = [
      {
        name = "competitor-analysis";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/competitor-analysis";
      }
      {
        name = "customer-journey-map";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/customer-journey-map";
      }
      {
        name = "market-segments";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/market-segments";
      }
      {
        name = "market-sizing";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/market-sizing";
      }
      {
        name = "sentiment-analysis";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/sentiment-analysis";
      }
      {
        name = "survey-design";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/survey-design";
      }
      {
        name = "user-personas";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/user-personas";
      }
      {
        name = "user-segmentation";
        source = "phuryn/pm-skills";
        path = "pm-market-research/skills/user-segmentation";
      }
    ];
  };
  pm-data-analytics = {
    description = "Data analytics skills for PMs: SQL query generation and cohort analysis. Analyze user data, generate queries, and identify retention patterns.";
    skills = [
      {
        name = "ab-test-analysis";
        source = "phuryn/pm-skills";
        path = "pm-data-analytics/skills/ab-test-analysis";
      }
      {
        name = "cohort-analysis";
        source = "phuryn/pm-skills";
        path = "pm-data-analytics/skills/cohort-analysis";
      }
      {
        name = "sql-queries";
        source = "phuryn/pm-skills";
        path = "pm-data-analytics/skills/sql-queries";
      }
    ];
  };
  pm-go-to-market = {
    description = "Go-to-market skills for PMs: GTM strategy, growth loops, GTM motions, beachhead segments, and ideal customer profiles.";
    skills = [
      {
        name = "beachhead-segment";
        source = "phuryn/pm-skills";
        path = "pm-go-to-market/skills/beachhead-segment";
      }
      {
        name = "competitive-battlecard";
        source = "phuryn/pm-skills";
        path = "pm-go-to-market/skills/competitive-battlecard";
      }
      {
        name = "growth-loops";
        source = "phuryn/pm-skills";
        path = "pm-go-to-market/skills/growth-loops";
      }
      {
        name = "gtm-motions";
        source = "phuryn/pm-skills";
        path = "pm-go-to-market/skills/gtm-motions";
      }
      {
        name = "gtm-strategy";
        source = "phuryn/pm-skills";
        path = "pm-go-to-market/skills/gtm-strategy";
      }
      {
        name = "ideal-customer-profile";
        source = "phuryn/pm-skills";
        path = "pm-go-to-market/skills/ideal-customer-profile";
      }
    ];
  };
  pm-marketing-growth = {
    description = "Product marketing and growth skills: marketing ideas, value proposition statements, North Star metrics, product naming, and positioning.";
    skills = [
      {
        name = "marketing-ideas";
        source = "phuryn/pm-skills";
        path = "pm-marketing-growth/skills/marketing-ideas";
      }
      {
        name = "north-star-metric";
        source = "phuryn/pm-skills";
        path = "pm-marketing-growth/skills/north-star-metric";
      }
      {
        name = "positioning-ideas";
        source = "phuryn/pm-skills";
        path = "pm-marketing-growth/skills/positioning-ideas";
      }
      {
        name = "product-name";
        source = "phuryn/pm-skills";
        path = "pm-marketing-growth/skills/product-name";
      }
      {
        name = "value-prop-statements";
        source = "phuryn/pm-skills";
        path = "pm-marketing-growth/skills/value-prop-statements";
      }
    ];
  };
  pm-toolkit = {
    description = "PM utility skills: resume review, NDA drafting, privacy policy generation, and grammar/flow checking. Essential tools for product managers beyond core product work.";
    skills = [
      {
        name = "draft-nda";
        source = "phuryn/pm-skills";
        path = "pm-toolkit/skills/draft-nda";
      }
      {
        name = "grammar-check";
        source = "phuryn/pm-skills";
        path = "pm-toolkit/skills/grammar-check";
      }
      {
        name = "privacy-policy";
        source = "phuryn/pm-skills";
        path = "pm-toolkit/skills/privacy-policy";
      }
      {
        name = "review-resume";
        source = "phuryn/pm-skills";
        path = "pm-toolkit/skills/review-resume";
      }
    ];
  };
  pm-ai-shipping = {
    description = "AI shipping skills from phuryn/product-engineering, including cross-boundary code review, documentation checks, and release checks.";
    skills = [
      {
        name = "pm-code-review";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/code-review";
      }
      {
        name = "derive-tests";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/derive-tests";
      }
      {
        name = "document-app";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/document-app";
      }
      {
        name = "independent-review";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/independent-review";
      }
      {
        name = "intended-vs-implemented";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/intended-vs-implemented";
      }
      {
        name = "release-gate";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/release-gate";
      }
      {
        name = "ship-check";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/ship-check";
      }
      {
        name = "shipping-artifacts";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/shipping-artifacts";
      }
      {
        name = "static-audit";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/static-audit";
      }
      {
        name = "test-harness";
        source = "phuryn/product-engineering";
        path = "ai-shipping/skills/test-harness";
      }
    ];
  };
}

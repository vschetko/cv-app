Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # The sitemap for search engines; robots.txt (in public/) points to it.
  get "sitemap.xml", to: "sitemaps#show", as: :sitemap, defaults: { format: :xml }

  # English lives at "/", so "/en" would be a duplicate URL: send it home for good.
  get "en", to: redirect("/", status: 301)

  # The Base CV: "/" in English, "/pl" in Polish.
  scope "(:locale)", locale: /pl/ do
    root "cv#show", format: false
    get "cv.pdf", to: "cv_pdfs#show", as: :cv_pdf, format: false
  end

  namespace :admin do
    root "dashboard#show"
    resource :session, only: %i[ new create destroy ]
    resource :profile, only: %i[ show update ]
    resource :skills, only: %i[ show update ]
    resources :experiences, only: %i[ index show create update destroy ]
    resource :education, only: %i[ show update ]
    resource :languages, only: %i[ show update ]
    resource :projects, only: %i[ show update ]
    resources :revisions, only: %i[ index show ] do
      post :restore, on: :member
    end
    resources :variants, only: %i[ index show create update destroy ] do
      post :regenerate_link, on: :member
      post :draft, on: :collection
    end
  end

  get ":code", to: "errors#show", constraints: { code: /400|404|406|422/ }, format: false
end

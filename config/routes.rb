Rails.application.routes.draw do
  resource :sessao, only: %i[ new create destroy ]
  resource :senha, only: %i[ edit update ]
  resources :usuarios, only: %i[ index new create edit update ]
  resources :tickets, only: %i[ index show new create destroy ] do
    collection do
      get :history
      get :lookup
    end
    resource :saida, only: %i[ new create ]
  end
  resources :tickets_perdidos, only: %i[ new create ]
  resources :termos_de_retirada, only: %i[ index show new create edit update ]
  resources :tabelas_de_preco
  resources :taxas_de_cartao, only: %i[ index update ]
  resources :outros_recebimentos, only: %i[ index create destroy ]
  resources :fechamentos_de_turno, only: %i[ index show new create ] do
    get :report, on: :collection
  end
  resources :depositos_bancarios, only: %i[ index show create destroy ]
  resources :lancamentos_de_cartao, only: %i[ index create destroy ] do
    post :preview, on: :collection
  end
  resources :valores_iniciais, only: %i[ new create destroy ]
  resources :outros_recebimentos_do_turno, only: %i[ edit update destroy ]
  resources :tickets_do_turno, only: %i[ new create edit update destroy ]
  resources :convenios, only: %i[ index new create edit update ] do
    get :report, on: :member
  end
  resources :mensalistas, only: %i[ index new create edit update ] do
    resources :pagamentos, controller: "pagamentos_mensalistas", only: %i[ index create destroy ]
  end

  root "tickets#index"
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end

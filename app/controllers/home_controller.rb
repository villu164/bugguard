class HomeController < ApplicationController
  allow_unauthenticated_access only: %i[ index ]

  def index
    if authenticated?
      redirect_to dashboards_show_path
    end
  end
end

class DashboardsController < ApplicationController
  def show
    @submissions = Current.user.submissions
  end
end

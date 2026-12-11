class AddJobTitleToVariants < ActiveRecord::Migration[8.1]
  def change
    add_column :variants, :job_title, :string
  end
end

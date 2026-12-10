namespace :cv do
  desc "Copy the Base CV from config/cv.yml into the database, for each section whose table is empty"
  task import: :environment do
    imported = BaseCv::Import.call
    puts imported.any? ? "Imported #{imported.to_sentence} from config/cv.yml" : "Nothing to import: the Base CV is in the database"
  end
end
